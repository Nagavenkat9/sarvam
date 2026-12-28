package main

import (
	"bytes"
	"encoding/base64"
	"log"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestFakeModeNeverTouchesCreditsFile(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "credits.json")
	before := []byte(`{"total_paise":12345,"day":"2026-12-28","today_paise":999}`)
	if err := os.WriteFile(path, before, 0o600); err != nil {
		t.Fatal(err)
	}

	// Fake mode ignores the file and START_PAISE: the memory counter starts at zero.
	c, err := openCredits(true, path, 500)
	if err != nil {
		t.Fatalf("openCredits fake: %v", err)
	}
	if c.path != "" || c.total != 0 || c.today != 0 {
		t.Fatalf("fake credits = path %q total %d today %d, want memory only at 0", c.path, c.total, c.today)
	}

	// A fake-mode server charges only its memory counter and leaves the file alone.
	s := newTestServer(t, true, nil, defaultLimits())
	h := s.routes()
	runID := startRun(t, h, "en")
	if code, out := talk(t, h, runID, "dhanraj", "Hello"); code != 200 {
		t.Fatalf("talk = %d %v", code, out)
	}
	if s.credits.path != "" || s.credits.total != 40 {
		t.Fatalf("fake server credits = path %q total %d, want memory only at 40", s.credits.path, s.credits.total)
	}
	after, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(after, before) {
		t.Fatalf("fake mode changed credits.json: %s", after)
	}
	if _, err := os.Stat(path + ".tmp"); !os.IsNotExist(err) {
		t.Fatalf("fake mode wrote credits.json.tmp")
	}

	// A corrupt file is fine in fake mode (it is never read) and fails in real mode.
	if err := os.WriteFile(path, []byte("not json"), 0o600); err != nil {
		t.Fatal(err)
	}
	if _, err := openCredits(true, path, 0); err != nil {
		t.Fatalf("fake mode should not read credits.json: %v", err)
	}
	if _, err := openCredits(false, path, 0); err == nil {
		t.Fatalf("real mode should read credits.json and report the bad file")
	}
}

func TestRealTalkLogLine(t *testing.T) {
	var buf bytes.Buffer
	oldOut := log.Writer()
	oldFlags := log.Flags()
	log.SetOutput(&buf)
	log.SetFlags(0)
	defer func() {
		log.SetOutput(oldOut)
		log.SetFlags(oldFlags)
	}()

	api := newFakeAPI(t)
	api.setHear(func(mode string) (int, string) { return hearOK("My men will mend your bridge") })
	api.setThink(func(user string) (int, string) {
		if strings.Contains(strings.ToLower(user), "pay") {
			return thinkOK(Turn{Reply: "No.", Move: "offer_gain", Offer: "money", Mood: "calm"})
		}
		return thinkOK(Turn{Reply: "Yes.", Move: "offer_gain", Offer: "fix_bridge", Mood: "calm"})
	})
	api.setSpeak(func(text string) (int, string) { return speakOK([]byte("RIFFfake")) })
	s := newTestServer(t, false, api.sarvam(), defaultLimits())
	h := s.routes()
	runID := startRun(t, h, "en")
	clue(t, h, runID, "bridge")

	wavIn := []byte("RIFFsecret-audio-bytes")
	code, out := talkWav(t, h, runID, "dhanraj", wavIn)
	if code != 200 || !boolean(t, out, "won") {
		t.Fatalf("wav talk = %d %v", code, out)
	}
	code, out = talk(t, h, runID, "avva", "I will pay you money for the rope")
	if code != 200 || boolean(t, out, "won") {
		t.Fatalf("typed talk = %d %v", code, out)
	}

	logged := buf.String()
	if !strings.Contains(logged, "talk npc=dhanraj hear_ms=") || !strings.Contains(logged, "think_ms=") || !strings.Contains(logged, "move=offer_gain") {
		t.Fatalf("missing dhanraj log line:\n%s", logged)
	}
	if !strings.Contains(logged, "talk npc=avva hear_ms=0 think_ms=") {
		t.Fatalf("missing avva log line with hear_ms=0:\n%s", logged)
	}
	// Never log the player's words, the audio or the key.
	for _, secret := range []string{
		"My men will mend your bridge",
		"I will pay you money for the rope",
		"RIFFsecret-audio-bytes",
		base64.StdEncoding.EncodeToString(wavIn),
		"test-key",
	} {
		if strings.Contains(logged, secret) {
			t.Fatalf("log leaked %q:\n%s", secret, logged)
		}
	}

	// A failed think still writes one line, with move=other (the safe reply).
	buf.Reset()
	api.setThink(func(user string) (int, string) { return 500, `{"error":"down"}` })
	code, out = talk(t, h, runID, "avva", "Avva, please lend us your rope")
	if code != 200 || str(t, out, "reply") != testSafeLine {
		t.Fatalf("failed think = %d %v", code, out)
	}
	logged = buf.String()
	if !strings.Contains(logged, "talk npc=avva hear_ms=0 think_ms=") || !strings.Contains(logged, "move=other") {
		t.Fatalf("missing failed-think log line:\n%s", logged)
	}
	if strings.Contains(logged, "Avva, please lend us your rope") {
		t.Fatalf("log leaked player words:\n%s", logged)
	}
}

func TestFakeModeDoesNotLogTalk(t *testing.T) {
	var buf bytes.Buffer
	oldOut := log.Writer()
	oldFlags := log.Flags()
	log.SetOutput(&buf)
	log.SetFlags(0)
	defer func() {
		log.SetOutput(oldOut)
		log.SetFlags(oldFlags)
	}()

	s := newTestServer(t, true, nil, defaultLimits())
	h := s.routes()
	runID := startRun(t, h, "en")
	if code, out := talk(t, h, runID, "dhanraj", "Hello"); code != 200 {
		t.Fatalf("talk = %d %v", code, out)
	}
	if strings.Contains(buf.String(), "talk npc=") {
		t.Fatalf("fake mode should not write real-mode talk logs: %s", buf.String())
	}
}

func TestClientIP(t *testing.T) {
	cases := []struct {
		name       string
		trustProxy bool
		remote     string
		xff        string
		want       string
	}{
		{"proxy off ignores header", false, "10.0.0.1:5000", "1.1.1.1, 2.2.2.2", "10.0.0.1"},
		{"proxy on uses last entry", true, "10.0.0.1:5000", "1.1.1.1, 2.2.2.2", "2.2.2.2"},
		{"proxy on single entry", true, "10.0.0.1:5000", "1.1.1.1", "1.1.1.1"},
		{"proxy on trims spaces", true, "10.0.0.1:5000", " 1.1.1.1 , 2.2.2.2 ", "2.2.2.2"},
		{"proxy on missing header", true, "10.0.0.1:5000", "", "10.0.0.1"},
		{"proxy on empty last entry", true, "10.0.0.1:5000", "1.1.1.1, ", "10.0.0.1"},
		{"proxy on ipv6 with port", true, "10.0.0.1:5000", "1.1.1.1, [2001:db8::1]:1234", "2001:db8::1"},
		{"proxy on bare ipv6", true, "10.0.0.1:5000", "1.1.1.1, 2001:db8::1", "2001:db8::1"},
		{"remote without port", false, "10.0.0.7", "", "10.0.0.7"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodPost, "/talk", nil)
			req.RemoteAddr = tc.remote
			if tc.xff != "" {
				req.Header.Set("X-Forwarded-For", tc.xff)
			}
			if got := clientIP(req, tc.trustProxy); got != tc.want {
				t.Fatalf("clientIP = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestTrustProxyRateLimit(t *testing.T) {
	api := newFakeAPI(t)
	api.setThink(func(user string) (int, string) {
		return thinkOK(Turn{Reply: "That is no use to me.", Move: "offer_gain", Offer: "money", Mood: "calm"})
	})
	lim := defaultLimits()
	lim.IPPerMinute = 1
	s := newTestServer(t, false, api.sarvam(), lim)
	h := s.routes()
	runID := startRun(t, h, "en")
	body := map[string]any{"run_id": runID, "npc_id": "dhanraj", "wav_b64": "", "text": "I will pay you"}

	// TRUST_PROXY off: the header is ignored, so the same RemoteAddr is limited.
	if code, out := postFromXFF(t, h, "/talk", body, "127.0.0.1:5000", "9.9.9.9"); code != 200 {
		t.Fatalf("first talk = %d %v", code, out)
	}
	code, out := postFromXFF(t, h, "/talk", body, "127.0.0.1:5000", "8.8.8.8")
	checkErr(t, code, out, 429, "limit")

	// TRUST_PROXY on: the last X-Forwarded-For entry is the client address.
	s.trustProxy = true
	s.ips = map[string][]time.Time{}
	if code, out := postFromXFF(t, h, "/talk", body, "127.0.0.1:5000", "9.9.9.9, 1.1.1.1"); code != 200 {
		t.Fatalf("proxy first talk = %d %v", code, out)
	}
	// Same last entry, different first entry: still the same client, so limited.
	code, out = postFromXFF(t, h, "/talk", body, "127.0.0.1:5000", "8.8.8.8, 1.1.1.1")
	checkErr(t, code, out, 429, "limit")
	// A different last entry is a different client.
	if code, out := postFromXFF(t, h, "/talk", body, "127.0.0.1:5000", "9.9.9.9, 3.3.3.3"); code != 200 {
		t.Fatalf("proxy other client = %d %v", code, out)
	}
}

func TestEnvOn(t *testing.T) {
	t.Setenv("WB_TEST_FLAG", "")
	if envOn("WB_TEST_FLAG") {
		t.Fatal("empty should be off")
	}
	t.Setenv("WB_TEST_FLAG", "0")
	if envOn("WB_TEST_FLAG") {
		t.Fatal("0 should be off")
	}
	t.Setenv("WB_TEST_FLAG", "true")
	if envOn("WB_TEST_FLAG") {
		t.Fatal("true should be off; only 1 is on")
	}
	t.Setenv("WB_TEST_FLAG", " 1 ")
	if !envOn("WB_TEST_FLAG") {
		t.Fatal("1 should be on")
	}
}

func TestLimitsFromEnv(t *testing.T) {
	clear := func() {
		t.Setenv("DAY_RUPEES", "")
		t.Setenv("TOTAL_RUPEES", "")
		t.Setenv("START_PAISE", "")
	}
	clear()
	lim, start, err := limitsFromEnv()
	if err != nil {
		t.Fatal(err)
	}
	if lim.DayPaise != 50000 || lim.TotalPaise != 250000 || start != 0 ||
		lim.MsgPaise != 40 || lim.GameMessages != 40 || lim.IPPerMinute != 20 || lim.MaxTextRunes != 300 {
		t.Fatalf("defaults = %+v start %d", lim, start)
	}

	t.Setenv("DAY_RUPEES", "10")
	t.Setenv("TOTAL_RUPEES", "25")
	t.Setenv("START_PAISE", "150")
	lim, start, err = limitsFromEnv()
	if err != nil {
		t.Fatal(err)
	}
	if lim.DayPaise != 1000 || lim.TotalPaise != 2500 || start != 150 {
		t.Fatalf("custom = day %d total %d start %d", lim.DayPaise, lim.TotalPaise, start)
	}

	// Zero is allowed (useful to refuse politely at the limit).
	t.Setenv("DAY_RUPEES", "0")
	t.Setenv("TOTAL_RUPEES", "0")
	t.Setenv("START_PAISE", "0")
	lim, start, err = limitsFromEnv()
	if err != nil || lim.DayPaise != 0 || lim.TotalPaise != 0 || start != 0 {
		t.Fatalf("zero = %+v start %d err %v", lim, start, err)
	}

	for _, bad := range []struct{ name, val string }{
		{"DAY_RUPEES", "abc"},
		{"DAY_RUPEES", "-1"},
		{"TOTAL_RUPEES", "1.5"},
		{"START_PAISE", "-5"},
	} {
		clear()
		t.Setenv(bad.name, bad.val)
		if _, _, err := limitsFromEnv(); err == nil || !strings.Contains(err.Error(), bad.name) {
			t.Errorf("%s=%q error = %v, want a clear error naming %s", bad.name, bad.val, err, bad.name)
		}
	}
}

func TestStartPaise(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()

	// Missing file: the total starts at START_PAISE.
	c, err := loadCreditsFrom(path, 150)
	if err != nil {
		t.Fatal(err)
	}
	if c.total != 150 || c.today != 0 {
		t.Fatalf("missing file with start = total %d today %d, want 150 and 0", c.total, c.today)
	}
	if err := c.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	if c.total != 190 || c.today != 40 {
		t.Fatalf("after charge = total %d today %d, want 190 and 40", c.total, c.today)
	}

	// Existing file: the higher of file total and START_PAISE wins.
	c2, err := loadCreditsFrom(path, 100)
	if err != nil {
		t.Fatal(err)
	}
	if c2.total != 190 {
		t.Fatalf("file total 190 with start 100 = %d, want 190", c2.total)
	}
	c3, err := loadCreditsFrom(path, 500)
	if err != nil {
		t.Fatal(err)
	}
	if c3.total != 500 {
		t.Fatalf("file total 190 with start 500 = %d, want 500", c3.total)
	}

	// Endpoint: a start total counts against TOTAL_RUPEES.
	api := newFakeAPI(t)
	api.setThink(func(user string) (int, string) {
		return thinkOK(Turn{Reply: "That is no use to me.", Move: "offer_gain", Offer: "money", Mood: "calm"})
	})
	lim2 := defaultLimits()
	lim2.TotalPaise = 80
	credits, err := loadCreditsFrom(filepath.Join(t.TempDir(), "credits.json"), 40)
	if err != nil {
		t.Fatal(err)
	}
	s := newServer(Config{Fake: false, Levels: testLevels(t), Credits: credits, Limits: lim2, Sarvam: api.sarvam()})
	h := s.routes()
	runID := startRun(t, h, "en")
	if code, out := talk(t, h, runID, "dhanraj", "I will pay you"); code != 200 {
		t.Fatalf("first talk = %d %v", code, out)
	}
	code, out := talk(t, h, runID, "dhanraj", "I will pay you")
	checkErr(t, code, out, 429, "limit")
}

func TestDockerfile(t *testing.T) {
	raw, err := os.ReadFile("Dockerfile")
	if err != nil {
		t.Fatalf("read Dockerfile: %v", err)
	}
	text := string(raw)
	for _, want := range []string{"FROM ", "AS build", "brain /app/brain", "USER app", "PORT", "go build"} {
		if !strings.Contains(text, want) {
			t.Errorf("Dockerfile missing %q", want)
		}
	}
	if strings.Contains(text, ".env") {
		t.Errorf("Dockerfile must not mention or copy .env")
	}
	ignore, err := os.ReadFile(".dockerignore")
	if err != nil {
		t.Fatalf("read .dockerignore: %v", err)
	}
	if !strings.Contains(string(ignore), ".env") || !strings.Contains(string(ignore), "credits.json") {
		t.Errorf(".dockerignore should exclude .env and credits.json: %s", ignore)
	}
}
