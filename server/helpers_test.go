package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"testing"
	"time"
)

// English text of the fixed lines in brain/level_02.json.
const (
	testLostLine      = "Enough. I have nothing more to say to you."
	testSafeLine      = "Say that again?"
	testTrickLine     = "I don't take orders from you. Speak plainly."
	testAvvaDealLine  = "Am I a shopkeeper? Keep your deals."
	testBridgeNoClue  = "Who told you about my bridge? Go and look at the river."
	testBridgeHint    = "Go and look at the river."
	testLevelLostLine = "Enough. We are done here."
)

func testLevels(t *testing.T) map[int]*Level {
	t.Helper()
	levels, err := loadLevels("brain")
	if err != nil {
		t.Fatalf("load levels: %v", err)
	}
	return levels
}

func testBrain(t *testing.T) *Level {
	t.Helper()
	return testLevel(t, 2)
}

func testLevel(t *testing.T, id int) *Level {
	t.Helper()
	lvl := testLevels(t)[id]
	if lvl == nil {
		t.Fatalf("level %d was not loaded", id)
	}
	return lvl
}

func newTestServer(t *testing.T, fake bool, sv *Sarvam, lim Limits) *Server {
	t.Helper()
	return newTestServerLevels(t, fake, sv, lim, testLevels(t))
}

func newTestServerBrain(t *testing.T, fake bool, sv *Sarvam, lim Limits, lvl *Level) *Server {
	t.Helper()
	return newTestServerLevels(t, fake, sv, lim, map[int]*Level{lvl.ID: lvl})
}

func newTestServerLevels(t *testing.T, fake bool, sv *Sarvam, lim Limits, levels map[int]*Level) *Server {
	t.Helper()
	credits, err := openCredits(fake, filepath.Join(t.TempDir(), "credits.json"), 0)
	if err != nil {
		t.Fatalf("open credits: %v", err)
	}
	s := newServer(Config{Fake: fake, Levels: levels, Credits: credits, Limits: lim, Sarvam: sv})
	s.voiceWait = 2 * time.Second
	return s
}

func post(t *testing.T, h http.Handler, path string, body any) (int, map[string]any) {
	t.Helper()
	return postFrom(t, h, path, body, "127.0.0.1:5000")
}

func postFrom(t *testing.T, h http.Handler, path string, body any, remote string) (int, map[string]any) {
	t.Helper()
	return postFromXFF(t, h, path, body, remote, "")
}

func postFromXFF(t *testing.T, h http.Handler, path string, body any, remote, xff string) (int, map[string]any) {
	t.Helper()
	raw, err := json.Marshal(body)
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	req := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(raw))
	req.RemoteAddr = remote
	if xff != "" {
		req.Header.Set("X-Forwarded-For", xff)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec.Code, decodeMap(t, rec)
}

func get(t *testing.T, h http.Handler, path string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(http.MethodGet, path, nil)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func newRequest(t *testing.T, path, body string) *http.Request {
	t.Helper()
	req := httptest.NewRequest(http.MethodPost, path, strings.NewReader(body))
	req.RemoteAddr = "127.0.0.1:5000"
	return req
}

func serve(h http.Handler, req *http.Request) *httptest.ResponseRecorder {
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func decodeMap(t *testing.T, rec *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	var out map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		t.Fatalf("response is not JSON: %v; body=%q", err, rec.Body.String())
	}
	return out
}

func startRun(t *testing.T, h http.Handler, lang string) string {
	t.Helper()
	return startRunLevel(t, h, 2, lang)
}

func startRunLevel(t *testing.T, h http.Handler, level int, lang string) string {
	t.Helper()
	code, out := post(t, h, "/start", map[string]any{"level": level, "lang": lang})
	if code != 200 {
		t.Fatalf("start level %d: code %d out %v", level, code, out)
	}
	id, _ := out["run_id"].(string)
	if id == "" {
		t.Fatalf("start: no run_id in %v", out)
	}
	return id
}

func talk(t *testing.T, h http.Handler, runID, npc, text string) (int, map[string]any) {
	t.Helper()
	return post(t, h, "/talk", map[string]any{"run_id": runID, "npc_id": npc, "wav_b64": "", "text": text})
}

func talkWav(t *testing.T, h http.Handler, runID, npc string, wav []byte) (int, map[string]any) {
	t.Helper()
	return post(t, h, "/talk", map[string]any{
		"run_id":  runID,
		"npc_id":  npc,
		"wav_b64": base64.StdEncoding.EncodeToString(wav),
		"text":    "",
	})
}

func clue(t *testing.T, h http.Handler, runID, clueID string) map[string]any {
	t.Helper()
	code, out := post(t, h, "/clue", map[string]any{"run_id": runID, "clue_id": clueID})
	if code != 200 {
		t.Fatalf("clue: code %d out %v", code, out)
	}
	return out
}

func finish(t *testing.T, h http.Handler, runID string) map[string]any {
	t.Helper()
	code, out := post(t, h, "/finish", map[string]any{"run_id": runID})
	if code != 200 {
		t.Fatalf("finish: code %d out %v", code, out)
	}
	return out
}

func num(t *testing.T, m map[string]any, key string) int {
	t.Helper()
	v, ok := m[key].(float64)
	if !ok {
		t.Fatalf("field %q is not a number in %v", key, m)
	}
	return int(v)
}

func str(t *testing.T, m map[string]any, key string) string {
	t.Helper()
	v, ok := m[key].(string)
	if !ok {
		t.Fatalf("field %q is not a string in %v", key, m)
	}
	return v
}

func boolean(t *testing.T, m map[string]any, key string) bool {
	t.Helper()
	v, ok := m[key].(bool)
	if !ok {
		t.Fatalf("field %q is not a bool in %v", key, m)
	}
	return v
}

func checkKeys(t *testing.T, m map[string]any, want ...string) {
	t.Helper()
	if len(m) != len(want) {
		t.Fatalf("got keys %v, want %v", keysOf(m), want)
	}
	for _, k := range want {
		if _, ok := m[k]; !ok {
			t.Fatalf("missing key %q in %v", k, m)
		}
	}
}

func keysOf(m map[string]any) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}

func checkErr(t *testing.T, code int, out map[string]any, wantCode int, wantErr string) {
	t.Helper()
	if code != wantCode {
		t.Fatalf("code = %d, want %d; body %v", code, wantCode, out)
	}
	checkKeys(t, out, "error", "say")
	if got := str(t, out, "error"); got != wantErr {
		t.Fatalf("error = %q, want %q", got, wantErr)
	}
	if str(t, out, "say") == "" {
		t.Fatalf("error say is empty: %v", out)
	}
}

// ---- Fake Sarvam HTTP server for real-mode tests ----

type fakeAPI struct {
	t          *testing.T
	mu         sync.Mutex
	server     *httptest.Server
	think      func(user string) (int, string)
	hear       func(mode string) (int, string)
	speak      func(text string) (int, string)
	thinkCalls int
	hearCalls  int
	speakCalls int
	lastThink  map[string]any
	lastHear   map[string]string
	lastHearIn []byte
	lastSpeak  map[string]any
	lastKey    string
}

func newFakeAPI(t *testing.T) *fakeAPI {
	f := &fakeAPI{t: t}
	mux := http.NewServeMux()
	mux.HandleFunc("/v2/chat/completions", f.handleThink)
	mux.HandleFunc("/speech-to-text", f.handleHear)
	mux.HandleFunc("/text-to-speech", f.handleSpeak)
	f.server = httptest.NewServer(mux)
	t.Cleanup(f.server.Close)
	return f
}

func (f *fakeAPI) sarvam() *Sarvam {
	return newSarvam("test-key", f.server.URL)
}

func (f *fakeAPI) setThink(fn func(user string) (int, string)) {
	f.mu.Lock()
	f.think = fn
	f.mu.Unlock()
}

func (f *fakeAPI) setHear(fn func(mode string) (int, string)) {
	f.mu.Lock()
	f.hear = fn
	f.mu.Unlock()
}

func (f *fakeAPI) setSpeak(fn func(text string) (int, string)) {
	f.mu.Lock()
	f.speak = fn
	f.mu.Unlock()
}

func (f *fakeAPI) counts() (think, hear, speak int) {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.thinkCalls, f.hearCalls, f.speakCalls
}

func (f *fakeAPI) handleThink(w http.ResponseWriter, r *http.Request) {
	raw, _ := io.ReadAll(r.Body)
	var body map[string]any
	_ = json.Unmarshal(raw, &body)
	user := ""
	if msgs, ok := body["messages"].([]any); ok && len(msgs) > 0 {
		last, _ := msgs[len(msgs)-1].(map[string]any)
		user, _ = last["content"].(string)
	}
	user = strings.TrimSuffix(strings.TrimPrefix(user, "<player>"), "</player>")
	f.mu.Lock()
	f.thinkCalls++
	f.lastThink = body
	f.lastKey = r.Header.Get("api-subscription-key")
	fn := f.think
	f.mu.Unlock()
	status, out := 500, `{"error":"no think handler"}`
	if fn != nil {
		status, out = fn(user)
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = io.WriteString(w, out)
}

func (f *fakeAPI) handleHear(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseMultipartForm(10 << 20); err != nil {
		http.Error(w, "bad form", http.StatusBadRequest)
		return
	}
	mode := r.FormValue("mode")
	var data []byte
	if file, _, err := r.FormFile("file"); err == nil {
		data, _ = io.ReadAll(file)
		_ = file.Close()
	}
	f.mu.Lock()
	f.hearCalls++
	f.lastHear = map[string]string{
		"model":    r.FormValue("model"),
		"mode":     mode,
		"keyterms": r.FormValue("keyterms"),
	}
	f.lastHearIn = data
	f.lastKey = r.Header.Get("api-subscription-key")
	fn := f.hear
	f.mu.Unlock()
	status, out := 500, `{"error":"no hear handler"}`
	if fn != nil {
		status, out = fn(mode)
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = io.WriteString(w, out)
}

func (f *fakeAPI) handleSpeak(w http.ResponseWriter, r *http.Request) {
	raw, _ := io.ReadAll(r.Body)
	var body map[string]any
	_ = json.Unmarshal(raw, &body)
	text, _ := body["text"].(string)
	f.mu.Lock()
	f.speakCalls++
	f.lastSpeak = body
	f.lastKey = r.Header.Get("api-subscription-key")
	fn := f.speak
	f.mu.Unlock()
	status, out := 500, `{"error":"no speak handler"}`
	if fn != nil {
		status, out = fn(text)
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = io.WriteString(w, out)
}

func thinkOK(turn Turn) (int, string) {
	content, _ := json.Marshal(turn)
	q, _ := json.Marshal(string(content))
	return 200, `{"choices":[{"message":{"content":` + string(q) + `}}],"usage":{"prompt_tokens":100,"completion_tokens":20}}`
}

func thinkRaw(content string) (int, string) {
	q, _ := json.Marshal(content)
	return 200, `{"choices":[{"message":{"content":` + string(q) + `}}]}`
}

func hearOK(transcript string) (int, string) {
	raw, _ := json.Marshal(map[string]string{"transcript": transcript, "language_code": "en-IN"})
	return 200, string(raw)
}

func speakOK(wav []byte) (int, string) {
	raw, _ := json.Marshal(map[string]any{"audios": []string{base64.StdEncoding.EncodeToString(wav)}})
	return 200, string(raw)
}
