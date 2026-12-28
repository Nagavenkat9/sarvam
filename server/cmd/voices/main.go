// Command voices makes the cutscene WAV files from content/level_*.json.
//
// Without -go it only prints what it would make and the number of characters.
// With -go it calls Bulbul and spends credits. Existing files are skipped.
package main

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
	"unicode/utf8"
)

const (
	speakModel = "bulbul:v4-flash"
	defaultURL = "https://api.sarvam.ai"
)

var langs = []string{"te", "hi", "en"}

var langCodes = map[string]string{"te": "te-IN", "hi": "hi-IN", "en": "en-IN"}

// speakers are the Bulbul v4 Flash voices for each cutscene character.
var speakers = map[string]map[string]string{
	"farmer":   {"te": "tarun_te_narration", "hi": "mukul_hi_suspense", "en": "sarang_en_narration"},
	"merchant": {"te": "tarun_te_narration", "hi": "ashok_hi_character", "en": "rustom_en_suspense"},
	"hero":     {"te": "pooja_te_conversation", "hi": "shubh_hi_stories_mixed", "en": "shubh_en_narration"},
	"clerk":    {"te": "tarun_te_narration", "hi": "shubh_hi_stories_mixed", "en": "shubh_en_narration"},
	"minister": {"te": "tarun_te_narration", "hi": "ashok_hi_character", "en": "sarang_en_narration"},
	"builder":  {"te": "tarun_te_narration", "hi": "ashok_hi_character", "en": "rustom_en_suspense"},
	"old_man":  {"te": "tarun_te_narration", "hi": "shubh_hi_stories_mixed", "en": "shubh_en_narration"},
}

var defaultSpeakers = map[string]string{
	"te": "tarun_te_narration",
	"hi": "shubh_hi_stories_mixed",
	"en": "shubh_en_narration",
}

type level struct {
	ID       int            `json:"id"`
	Cutscene []cutsceneLine `json:"cutscene"`
}

type cutsceneLine struct {
	Who   string            `json:"who"`
	Voice string            `json:"voice"`
	Text  map[string]string `json:"text"`
}

type job struct {
	Who     string
	Lang    string
	Voice   string
	Text    string
	Speaker string
	Path    string
}

func speakerFor(who, lang string) string {
	if s := speakers[who][lang]; s != "" {
		return s
	}
	if s := defaultSpeakers[lang]; s != "" {
		return s
	}
	return defaultSpeakers["en"]
}

// plan lists the files to make and the files that already exist.
func plan(levels []level, voicesDir string) (jobs []job, skipped []string) {
	for _, lvl := range levels {
		for _, line := range lvl.Cutscene {
			for _, lang := range langs {
				text := strings.TrimSpace(line.Text[lang])
				if text == "" {
					continue
				}
				j := job{
					Who:     line.Who,
					Lang:    lang,
					Voice:   line.Voice,
					Text:    text,
					Speaker: speakerFor(line.Who, lang),
					Path:    filepath.Join(voicesDir, line.Voice+"_"+lang+".wav"),
				}
				if _, err := os.Stat(j.Path); err == nil {
					skipped = append(skipped, j.Path)
					continue
				}
				jobs = append(jobs, j)
			}
		}
	}
	return jobs, skipped
}

func loadLevel(path string) (level, error) {
	var lvl level
	raw, err := os.ReadFile(path)
	if err != nil {
		return lvl, err
	}
	if err := json.Unmarshal(raw, &lvl); err != nil {
		return lvl, err
	}
	if len(lvl.Cutscene) == 0 {
		return lvl, fmt.Errorf("%s has no cutscene lines", path)
	}
	return lvl, nil
}

// loadLevels reads every content/level_*.json in dir.
func loadLevels(dir string) ([]level, error) {
	paths, err := filepath.Glob(filepath.Join(dir, "level_*.json"))
	if err != nil {
		return nil, err
	}
	sort.Strings(paths)
	if len(paths) == 0 {
		return nil, fmt.Errorf("no level_*.json files in %s", dir)
	}
	var levels []level
	for _, p := range paths {
		lvl, err := loadLevel(p)
		if err != nil {
			return nil, err
		}
		levels = append(levels, lvl)
	}
	return levels, nil
}

// findPaths works from the repo root, from server/, or from server/cmd/voices/.
func findPaths() (contentDir, voicesDir string, err error) {
	for _, root := range []string{".", "..", "../..", "../../.."} {
		dir := filepath.Join(root, "content")
		if _, statErr := os.Stat(filepath.Join(dir, "level_02.json")); statErr == nil {
			return dir, filepath.Join(root, "voices"), nil
		}
	}
	return "", "", errors.New("could not find content/level_02.json")
}

func main() {
	spend := flag.Bool("go", false, "actually call Sarvam and spend credits")
	flag.Parse()

	contentDir, voicesDir, err := findPaths()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	root := filepath.Dir(contentDir)

	levels, err := loadLevels(contentDir)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	jobs, skipped := plan(levels, voicesDir)
	for _, p := range skipped {
		fmt.Printf("skip  %s (already exists)\n", p)
	}
	if len(jobs) == 0 {
		fmt.Println("Nothing to make.")
		return
	}

	total := 0
	for _, j := range jobs {
		n := utf8.RuneCountInString(j.Text)
		total += n
		if !*spend {
			fmt.Printf("would make %s  (%s, %s, %s, %d chars)\n", j.Path, j.Who, j.Lang, j.Speaker, n)
		}
	}
	if !*spend {
		fmt.Printf("%d files, %d characters. Run with -go to spend credits and make them.\n", len(jobs), total)
		return
	}

	loadEnvFile(filepath.Join(root, "server", ".env"))
	key := strings.TrimSpace(os.Getenv("SARVAM_API_KEY"))
	if key == "" {
		fmt.Fprintln(os.Stderr, "SARVAM_API_KEY is missing. Put it in server/.env first.")
		os.Exit(1)
	}
	base := strings.TrimSpace(os.Getenv("SARVAM_BASE_URL"))
	if base == "" {
		base = defaultURL
	}
	if err := os.MkdirAll(voicesDir, 0o755); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	for _, j := range jobs {
		wav, err := speak(key, base, j.Text, j.Lang, j.Speaker)
		if err != nil {
			fmt.Fprintf(os.Stderr, "failed %s: %v\n", j.Path, err)
			os.Exit(1)
		}
		if err := os.WriteFile(j.Path, wav, 0o644); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		fmt.Printf("made  %s  (%d chars)\n", j.Path, utf8.RuneCountInString(j.Text))
	}
	fmt.Printf("Done: %d files, %d characters.\n", len(jobs), total)
}

func speak(key, base, text, lang, speaker string) ([]byte, error) {
	body := map[string]any{
		"text":               text,
		"language_code":      langCodes[lang],
		"model":              speakModel,
		"speaker":            speaker,
		"speech_sample_rate": 24000,
		"output_audio_codec": "wav",
	}
	raw, err := json.Marshal(body)
	if err != nil {
		return nil, err
	}
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, strings.TrimRight(base, "/")+"/text-to-speech", bytes.NewReader(raw))
	if err != nil {
		return nil, err
	}
	req.Header.Set("api-subscription-key", key)
	req.Header.Set("Content-Type", "application/json")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	respBody, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
	if err != nil {
		return nil, err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		msg := strings.TrimSpace(string(respBody))
		if len(msg) > 200 {
			msg = msg[:200]
		}
		return nil, fmt.Errorf("sarvam status %d: %s", resp.StatusCode, msg)
	}
	var out struct {
		Audios []string `json:"audios"`
	}
	if err := json.Unmarshal(respBody, &out); err != nil {
		return nil, err
	}
	if len(out.Audios) == 0 || out.Audios[0] == "" {
		return nil, errors.New("no audio in reply")
	}
	wav, err := base64.StdEncoding.DecodeString(out.Audios[0])
	if err != nil {
		return nil, err
	}
	if len(wav) == 0 {
		return nil, errors.New("empty audio in reply")
	}
	return wav, nil
}

// loadEnvFile reads a tiny KEY=VALUE file. Existing environment variables win.
func loadEnvFile(path string) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return
	}
	for k, v := range parseEnv(string(raw)) {
		if _, set := os.LookupEnv(k); !set {
			_ = os.Setenv(k, v)
		}
	}
}

func parseEnv(text string) map[string]string {
	out := map[string]string{}
	for _, line := range strings.Split(text, "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		line = strings.TrimSpace(strings.TrimPrefix(line, "export "))
		key, val, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key = strings.TrimSpace(key)
		val = strings.TrimSpace(val)
		if len(val) >= 2 && ((val[0] == '"' && val[len(val)-1] == '"') || (val[0] == '\'' && val[len(val)-1] == '\'')) {
			val = val[1 : len(val)-1]
		}
		if key != "" {
			out[key] = val
		}
	}
	return out
}
