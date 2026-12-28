package main

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

const (
	hearModel  = "saaras:v4"
	thinkModel = "sarvam-105b-conversations"
	speakModel = "bulbul:v4-flash"
)

// defaultSpeakers are real Bulbul v4 Flash voices, one per language.
var defaultSpeakers = map[string]string{
	"te": "tarun_te_narration",
	"hi": "shubh_hi_stories_mixed",
	"en": "shubh_en_narration",
}

func defaultSpeaker(lang string) string {
	if s := defaultSpeakers[lang]; s != "" {
		return s
	}
	return defaultSpeakers["en"]
}

// pickSpeaker chooses the character's voice for the language of the text.
func pickSpeaker(voice Text, lang string) string {
	if s := voice[lang]; s != "" {
		return s
	}
	return defaultSpeaker(lang)
}

var errStrictRejected = errors.New("strict rejected")

// Sarvam makes the three Sarvam calls: hear, think and speak.
type Sarvam struct {
	key     string
	baseURL string
	client  *http.Client
	strict  atomic.Bool
}

func newSarvam(key, baseURL string) *Sarvam {
	s := &Sarvam{
		key:     key,
		baseURL: strings.TrimRight(baseURL, "/"),
		client:  &http.Client{Timeout: 20 * time.Second},
	}
	s.strict.Store(true)
	return s
}

func (s *Sarvam) post(req *http.Request) (int, []byte, error) {
	resp, err := s.client.Do(req)
	if err != nil {
		return 0, nil, err
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil {
		return resp.StatusCode, nil, err
	}
	return resp.StatusCode, body, nil
}

func short(b []byte) string {
	s := strings.TrimSpace(string(b))
	if len(s) > 200 {
		s = s[:200]
	}
	return s
}

// ---- Hear: Saaras ----

// hear turns a WAV into text. It tries transcribe first, then codemix for
// players who mix languages, and keeps whichever gives words.
func (s *Sarvam) hear(ctx context.Context, wav []byte, keyterms []string) (string, string, error) {
	tr, lang, err := s.hearOnce(ctx, wav, keyterms, "transcribe")
	if err == nil && strings.TrimSpace(tr) != "" {
		return tr, lang, nil
	}
	tr2, lang2, err2 := s.hearOnce(ctx, wav, keyterms, "codemix")
	if err2 == nil && strings.TrimSpace(tr2) != "" {
		return tr2, lang2, nil
	}
	if err != nil {
		return "", "", err
	}
	if err2 != nil {
		return "", "", err2
	}
	return tr, lang, nil
}

func (s *Sarvam) hearOnce(ctx context.Context, wav []byte, keyterms []string, mode string) (string, string, error) {
	var buf bytes.Buffer
	mw := multipart.NewWriter(&buf)
	part, err := mw.CreateFormFile("file", "speech.wav")
	if err != nil {
		return "", "", err
	}
	if _, err := part.Write(wav); err != nil {
		return "", "", err
	}
	names, _ := json.Marshal(keyterms)
	for _, f := range [][2]string{
		{"model", hearModel},
		{"mode", mode},
		{"keyterms", string(names)},
	} {
		if err := mw.WriteField(f[0], f[1]); err != nil {
			return "", "", err
		}
	}
	if err := mw.Close(); err != nil {
		return "", "", err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.baseURL+"/speech-to-text", &buf)
	if err != nil {
		return "", "", err
	}
	req.Header.Set("api-subscription-key", s.key)
	req.Header.Set("Content-Type", mw.FormDataContentType())
	status, body, err := s.post(req)
	if err != nil {
		return "", "", err
	}
	if status < 200 || status >= 300 {
		return "", "", fmt.Errorf("hear: status %d: %s", status, short(body))
	}
	var out struct {
		Transcript   string `json:"transcript"`
		LanguageCode string `json:"language_code"`
	}
	if err := json.Unmarshal(body, &out); err != nil {
		return "", "", fmt.Errorf("hear reply: %w", err)
	}
	return out.Transcript, out.LanguageCode, nil
}

// ---- Think: Sarvam 105B ----

type chatMsg struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

// turnSchema builds the JSON schema from the level's own moves and offers.
func turnSchema(lvl *Level) map[string]any {
	return map[string]any{
		"type": "object",
		"properties": map[string]any{
			"reply": map[string]any{"type": "string"},
			"move":  map[string]any{"type": "string", "enum": lvl.moveNames()},
			"offer": map[string]any{"type": "string", "enum": lvl.offerNames()},
			"mood":  map[string]any{"type": "string", "enum": moods},
		},
		"required":             []string{"reply", "move", "offer", "mood"},
		"additionalProperties": false,
	}
}

// think asks Sarvam 105B for a reply and a label. It retries once on a
// failed call or bad JSON, then gives up so the caller can send a safe line.
func (s *Sarvam) think(ctx context.Context, sys string, history []Msg, user string, lvl *Level) (Turn, error) {
	msgs := []chatMsg{{Role: "system", Content: sys}}
	if len(history) > 6 {
		history = history[len(history)-6:]
	}
	for _, m := range history {
		content := m.Content
		if m.Role == "user" {
			content = "<player>" + escapePlayer(content) + "</player>"
		}
		msgs = append(msgs, chatMsg{Role: m.Role, Content: content})
	}
	msgs = append(msgs, chatMsg{Role: "user", Content: user})

	var lastErr error
	for attempt := 0; attempt < 2; attempt++ {
		turn, err := s.thinkOnce(ctx, msgs, s.strict.Load(), lvl)
		if errors.Is(err, errStrictRejected) {
			s.strict.Store(false)
			turn, err = s.thinkOnce(ctx, msgs, false, lvl)
		}
		if err == nil && validTurn(turn, lvl) {
			return turn, nil
		}
		if err == nil {
			err = errors.New("AI returned an invalid turn")
		}
		lastErr = err
	}
	return Turn{}, lastErr
}

func (s *Sarvam) thinkOnce(ctx context.Context, msgs []chatMsg, strict bool, lvl *Level) (Turn, error) {
	schema := map[string]any{
		"name":   "turn",
		"schema": turnSchema(lvl),
	}
	if strict {
		schema["strict"] = true
	}
	body := map[string]any{
		"model":       thinkModel,
		"temperature": 0.6,
		"max_tokens":  250,
		"messages":    msgs,
		"response_format": map[string]any{
			"type":        "json_schema",
			"json_schema": schema,
		},
	}
	raw, err := json.Marshal(body)
	if err != nil {
		return Turn{}, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.baseURL+"/v2/chat/completions", bytes.NewReader(raw))
	if err != nil {
		return Turn{}, err
	}
	req.Header.Set("api-subscription-key", s.key)
	req.Header.Set("Content-Type", "application/json")
	status, respBody, err := s.post(req)
	if err != nil {
		return Turn{}, err
	}
	if status == http.StatusBadRequest && strings.Contains(strings.ToLower(string(respBody)), "strict") {
		return Turn{}, errStrictRejected
	}
	if status < 200 || status >= 300 {
		return Turn{}, fmt.Errorf("think: status %d: %s", status, short(respBody))
	}
	var out struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
		Usage struct {
			PromptTokens     int `json:"prompt_tokens"`
			CompletionTokens int `json:"completion_tokens"`
		} `json:"usage"`
	}
	if err := json.Unmarshal(respBody, &out); err != nil {
		return Turn{}, fmt.Errorf("think reply: %w", err)
	}
	if len(out.Choices) == 0 {
		return Turn{}, errors.New("think reply has no choices")
	}
	content := stripFence(strings.TrimSpace(out.Choices[0].Message.Content))
	var turn Turn
	if err := json.Unmarshal([]byte(content), &turn); err != nil {
		return Turn{}, fmt.Errorf("think content is not JSON: %w", err)
	}
	return turn, nil
}

func stripFence(s string) string {
	if !strings.HasPrefix(s, "```") {
		return s
	}
	s = strings.TrimPrefix(s, "```json")
	s = strings.TrimPrefix(s, "```JSON")
	s = strings.TrimPrefix(s, "```")
	s = strings.TrimSuffix(s, "```")
	return strings.TrimSpace(s)
}

// ---- Speak: Bulbul ----

func langCode(lang string) string {
	switch lang {
	case "te":
		return "te-IN"
	case "hi":
		return "hi-IN"
	default:
		return "en-IN"
	}
}

func (s *Sarvam) speak(ctx context.Context, text, lang, speaker string) ([]byte, error) {
	if speaker == "" {
		speaker = defaultSpeaker(lang)
	}
	body := map[string]any{
		"text":               text,
		"language_code":      langCode(lang),
		"model":              speakModel,
		"speaker":            speaker,
		"speech_sample_rate": 24000,
		"output_audio_codec": "wav",
	}
	raw, err := json.Marshal(body)
	if err != nil {
		return nil, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.baseURL+"/text-to-speech", bytes.NewReader(raw))
	if err != nil {
		return nil, err
	}
	req.Header.Set("api-subscription-key", s.key)
	req.Header.Set("Content-Type", "application/json")
	status, respBody, err := s.post(req)
	if err != nil {
		return nil, err
	}
	if status < 200 || status >= 300 {
		return nil, fmt.Errorf("speak: status %d: %s", status, short(respBody))
	}
	var out struct {
		Audios []string `json:"audios"`
	}
	if err := json.Unmarshal(respBody, &out); err != nil {
		return nil, fmt.Errorf("speak reply: %w", err)
	}
	if len(out.Audios) == 0 || out.Audios[0] == "" {
		return nil, errors.New("speak reply has no audio")
	}
	b64 := out.Audios[0]
	if i := strings.Index(b64, ","); strings.HasPrefix(b64, "data:") && i >= 0 {
		b64 = b64[i+1:]
	}
	wav, err := base64.StdEncoding.DecodeString(b64)
	if err != nil {
		return nil, fmt.Errorf("speak audio base64: %w", err)
	}
	if len(wav) == 0 {
		return nil, errors.New("speak audio is empty")
	}
	return wav, nil
}

// ---- Voice store: background speech, served by GET /voice/{id} ----

type Voice struct {
	ready chan struct{}
	wav   []byte
	err   error
	at    time.Time
}

// Voices keeps finished and pending voice clips in memory.
type Voices struct {
	mu    sync.Mutex
	items map[string]*Voice
	cache map[string][]byte
	busy  map[string]*Voice // lines being made right now
	seq   int
	now   func() time.Time
}

func newVoices(now func() time.Time) *Voices {
	return &Voices{items: map[string]*Voice{}, cache: map[string][]byte{}, busy: map[string]*Voice{}, now: now}
}

// start returns a voice id at once and makes the audio in the background.
// Repeated text is served from the cache, so Bulbul is never paid twice.
func (v *Voices) start(text, lang, speaker string, fake bool, sv *Sarvam) string {
	if speaker == "" {
		speaker = defaultSpeaker(lang)
	}
	key := lang + "|" + speaker + "|" + text
	v.mu.Lock()
	v.seq++
	id := "v_" + strconv.Itoa(v.seq)
	v.cleanLocked()
	if wav, ok := v.cache[key]; ok {
		ch := make(chan struct{})
		close(ch)
		v.items[id] = &Voice{ready: ch, wav: wav, at: v.now()}
		v.mu.Unlock()
		return id
	}
	if item := v.busy[key]; item != nil {
		// The same line is already being made, so share it and pay once.
		v.items[id] = item
		v.mu.Unlock()
		return id
	}
	item := &Voice{ready: make(chan struct{}), at: v.now()}
	v.items[id] = item
	v.busy[key] = item
	v.mu.Unlock()

	go func() {
		var wav []byte
		var err error
		if fake {
			wav = silentWAV(250)
		} else {
			ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
			defer cancel()
			wav, err = sv.speak(ctx, text, lang, speaker)
		}
		v.mu.Lock()
		delete(v.busy, key)
		if err != nil {
			item.err = err
		} else {
			item.wav = wav
			if len(v.cache) < 500 {
				v.cache[key] = wav
			}
		}
		close(item.ready)
		v.mu.Unlock()
	}()
	return id
}

func (v *Voices) cleanLocked() {
	cut := v.now().Add(-10 * time.Minute)
	for id, item := range v.items {
		if item.at.Before(cut) {
			delete(v.items, id)
		}
	}
}

// wait waits up to wait for the audio, then reports whether it is ready.
func (v *Voices) wait(ctx context.Context, id string, wait time.Duration) ([]byte, bool) {
	v.mu.Lock()
	item := v.items[id]
	v.mu.Unlock()
	if item == nil {
		return nil, false
	}
	timer := time.NewTimer(wait)
	defer timer.Stop()
	select {
	case <-item.ready:
		if item.err != nil || len(item.wav) == 0 {
			return nil, false
		}
		return item.wav, true
	case <-timer.C:
		return nil, false
	case <-ctx.Done():
		return nil, false
	}
}

// silentWAV makes a short valid WAV of silence for fake mode.
func silentWAV(ms int) []byte {
	const rate = 24000
	n := rate * ms / 1000
	data := make([]byte, n*2)
	buf := make([]byte, 44+len(data))
	copy(buf[0:4], "RIFF")
	binary.LittleEndian.PutUint32(buf[4:8], uint32(36+len(data)))
	copy(buf[8:12], "WAVE")
	copy(buf[12:16], "fmt ")
	binary.LittleEndian.PutUint32(buf[16:20], 16)
	binary.LittleEndian.PutUint16(buf[20:22], 1) // PCM
	binary.LittleEndian.PutUint16(buf[22:24], 1) // mono
	binary.LittleEndian.PutUint32(buf[24:28], rate)
	binary.LittleEndian.PutUint32(buf[28:32], rate*2)
	binary.LittleEndian.PutUint16(buf[32:34], 2)
	binary.LittleEndian.PutUint16(buf[34:36], 16)
	copy(buf[36:40], "data")
	binary.LittleEndian.PutUint32(buf[40:44], uint32(len(data)))
	return buf
}
