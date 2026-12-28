package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

const (
	defaultAddr = ":5600"
	maxBody     = 6 << 20 // 6 MB, as asked in Person 2.md
	defaultURL  = "https://api.sarvam.ai"
)

// Config holds what the server needs to start.
type Config struct {
	Fake       bool
	TrustProxy bool
	Levels     map[int]*Level
	Credits    *Credits
	Limits     Limits
	Sarvam     *Sarvam
}

// Server keeps every game in memory and answers the HTTP routes.
type Server struct {
	fake       bool
	trustProxy bool
	levels     map[int]*Level
	sarvam     *Sarvam
	limits     Limits
	credits    *Credits
	voices     *Voices
	runs       map[string]*Run
	mu         sync.Mutex
	ips        map[string][]time.Time
	ipMu       sync.Mutex
	now        func() time.Time
	voiceWait  time.Duration
}

func newServer(cfg Config) *Server {
	now := time.Now
	lim := cfg.Limits
	if lim == (Limits{}) {
		lim = defaultLimits()
	}
	return &Server{
		fake:       cfg.Fake,
		trustProxy: cfg.TrustProxy,
		levels:     cfg.Levels,
		sarvam:     cfg.Sarvam,
		limits:     lim,
		credits:    cfg.Credits,
		voices:     newVoices(now),
		runs:       map[string]*Run{},
		ips:        map[string][]time.Time{},
		now:        now,
		voiceWait:  8 * time.Second,
	}
}

func (s *Server) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/health", s.handleHealth)
	mux.HandleFunc("/start", s.handleStart)
	mux.HandleFunc("/clue", s.handleClue)
	mux.HandleFunc("/puzzle", s.handlePuzzle)
	mux.HandleFunc("/talk", s.handleTalk)
	mux.HandleFunc("/retry", s.handleRetry)
	mux.HandleFunc("/finish", s.handleFinish)
	mux.HandleFunc("/voice/", s.handleVoice)
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		writeErr(w, http.StatusNotFound, "not_found", "Unknown address.")
	})
	return limitBody(mux)
}

func limitBody(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		r.Body = http.MaxBytesReader(w, r.Body, maxBody)
		next.ServeHTTP(w, r)
	})
}

func writeJSON(w http.ResponseWriter, code int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, code int, errCode, say string) {
	writeJSON(w, code, map[string]string{"error": errCode, "say": say})
}

func allow(w http.ResponseWriter, r *http.Request, method string) bool {
	if r.Method != method {
		writeErr(w, http.StatusMethodNotAllowed, "method_not_allowed", "Method not allowed.")
		return false
	}
	return true
}

func readJSON(w http.ResponseWriter, r *http.Request, dst any) bool {
	if err := json.NewDecoder(r.Body).Decode(dst); err != nil {
		writeErr(w, http.StatusBadRequest, "bad_request", "Bad request.")
		return false
	}
	return true
}

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodGet) {
		return
	}
	writeJSON(w, http.StatusOK, map[string]bool{"ok": true, "fake": s.fake})
}

func (s *Server) handleStart(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodPost) {
		return
	}
	var req struct {
		Level int    `json:"level"`
		Lang  string `json:"lang"`
	}
	if !readJSON(w, r, &req) {
		return
	}
	lvl := s.levels[req.Level]
	if lvl == nil {
		writeErr(w, http.StatusBadRequest, "bad_request", fmt.Sprintf("Level %d does not exist.", req.Level))
		return
	}
	lang := req.Lang
	if lang != "te" && lang != "hi" && lang != "en" {
		lang = "en"
	}
	run := newRun(lvl, lang, s.now())
	s.mu.Lock()
	s.cleanRunsLocked()
	for s.runs[run.ID] != nil {
		run.ID = newRunID()
	}
	s.runs[run.ID] = run
	s.mu.Unlock()
	writeJSON(w, http.StatusOK, struct {
		RunID    string `json:"run_id"`
		Level    int    `json:"level"`
		Patience int    `json:"patience"`
	}{run.ID, run.Level, lvl.Patience})
}

func (s *Server) handleClue(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodPost) {
		return
	}
	var req struct {
		RunID  string `json:"run_id"`
		ClueID string `json:"clue_id"`
	}
	if !readJSON(w, r, &req) {
		return
	}
	s.mu.Lock()
	run := s.runs[req.RunID]
	if run == nil {
		s.mu.Unlock()
		writeErr(w, http.StatusNotFound, "no_run", noRunSay)
		return
	}
	lvl := s.levels[run.Level]
	run.Seen = s.now()
	run.addClue(lvl, req.ClueID)
	clues := append([]string{}, run.Clues...)
	s.mu.Unlock()
	writeJSON(w, http.StatusOK, struct {
		Clues []string `json:"clues"`
		Total int      `json:"total"`
	}{clues, lvl.TotalClues})
}

func (s *Server) handlePuzzle(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodPost) {
		return
	}
	var req struct {
		RunID    string `json:"run_id"`
		PuzzleID string `json:"puzzle_id"`
	}
	if !readJSON(w, r, &req) {
		return
	}
	s.mu.Lock()
	run := s.runs[req.RunID]
	if run == nil {
		s.mu.Unlock()
		writeErr(w, http.StatusNotFound, "no_run", noRunSay)
		return
	}
	run.Seen = s.now()
	run.Puzzles[req.PuzzleID] = true
	s.mu.Unlock()
	writeJSON(w, http.StatusOK, map[string]bool{"ok": true})
}

func (s *Server) handleRetry(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodPost) {
		return
	}
	var req struct {
		RunID string `json:"run_id"`
		NPCID string `json:"npc_id"`
	}
	if !readJSON(w, r, &req) {
		return
	}
	s.mu.Lock()
	run := s.runs[req.RunID]
	if run == nil {
		s.mu.Unlock()
		writeErr(w, http.StatusNotFound, "no_run", noRunSay)
		return
	}
	lvl := s.levels[run.Level]
	state := run.NPCs[req.NPCID]
	if lvl.NPCs[req.NPCID] == nil || state == nil {
		s.mu.Unlock()
		writeErr(w, http.StatusBadRequest, "bad_request", "Unknown character.")
		return
	}
	run.Seen = s.now()
	state.Patience = lvl.Patience
	state.Streak = 0
	state.Lost = false
	state.History = nil
	run.Retries++
	patience := state.Patience
	s.mu.Unlock()
	writeJSON(w, http.StatusOK, map[string]int{"patience": patience})
}

func (s *Server) handleFinish(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodPost) {
		return
	}
	var req struct {
		RunID string `json:"run_id"`
	}
	if !readJSON(w, r, &req) {
		return
	}
	s.mu.Lock()
	run := s.runs[req.RunID]
	if run == nil {
		s.mu.Unlock()
		writeErr(w, http.StatusNotFound, "no_run", noRunSay)
		return
	}
	run.Seen = s.now()
	res := scoreRun(run, s.levels[run.Level])
	s.mu.Unlock()
	writeJSON(w, http.StatusOK, res)
}

func (s *Server) handleVoice(w http.ResponseWriter, r *http.Request) {
	if !allow(w, r, http.MethodGet) {
		return
	}
	id := strings.TrimPrefix(r.URL.Path, "/voice/")
	if id == "" || strings.Contains(id, "/") {
		writeErr(w, http.StatusNotFound, "not_found", "Voice not found.")
		return
	}
	wav, ok := s.voices.wait(r.Context(), id, s.voiceWait)
	if !ok {
		writeErr(w, http.StatusNotFound, "not_found", "Voice is not ready.")
		return
	}
	w.Header().Set("Content-Type", "audio/wav")
	w.Header().Set("Content-Length", fmt.Sprint(len(wav)))
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write(wav)
}

func main() {
	dir := findServerDir()
	loadEnvFile(filepath.Join(dir, ".env"))

	fake := envOn("FAKE")
	key := strings.TrimSpace(os.Getenv("SARVAM_API_KEY"))
	if err := configError(fake, key); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	levels, err := loadLevels(filepath.Join(dir, "brain"))
	if err != nil {
		log.Fatalf("could not load brain levels: %v", err)
	}
	lim, startPaise, err := limitsFromEnv()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	credits, err := openCredits(fake, filepath.Join(dir, "credits.json"), startPaise)
	if err != nil {
		log.Fatalf("could not load credits.json: %v", err)
	}

	cfg := Config{Fake: fake, TrustProxy: envOn("TRUST_PROXY"), Levels: levels, Credits: credits, Limits: lim}
	if !fake {
		base := strings.TrimSpace(os.Getenv("SARVAM_BASE_URL"))
		if base == "" {
			base = defaultURL
		}
		cfg.Sarvam = newSarvam(key, base)
	}
	srv := newServer(cfg)

	addr := listenAddr()
	ln, err := net.Listen("tcp", addr)
	if err != nil {
		log.Fatalf("could not listen on %s: %v", addr, err)
	}
	mode := "real"
	if fake {
		mode = "fake"
	}
	log.Printf("WHO BROKE YOU server on http://localhost%s (%s mode)", addr, mode)
	log.Fatal(http.Serve(ln, srv.routes()))
}

// envOn is true only when the named setting is exactly "1".
func envOn(name string) bool {
	return strings.TrimSpace(os.Getenv(name)) == "1"
}

// listenAddr uses PORT when it is set, otherwise :5600.
func listenAddr() string {
	if port := strings.TrimSpace(os.Getenv("PORT")); port != "" {
		return ":" + port
	}
	return defaultAddr
}

func configError(fake bool, key string) error {
	if !fake && strings.TrimSpace(key) == "" {
		return errors.New("SARVAM_API_KEY is missing. Put it in server/.env, or run with FAKE=1 to play without Sarvam.")
	}
	return nil
}

// findServerDir works whether the server is started from the repo root or from server/.
func findServerDir() string {
	var dirs []string
	dirs = append(dirs, ".")
	if exe, err := os.Executable(); err == nil {
		dirs = append(dirs, filepath.Dir(exe))
	}
	dirs = append(dirs, "server")
	for _, dir := range dirs {
		if _, err := os.Stat(filepath.Join(dir, "brain", "level_02.json")); err == nil {
			return dir
		}
	}
	return "."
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
