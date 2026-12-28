package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestParseEnv(t *testing.T) {
	text := strings.Join([]string{
		"# a comment",
		"",
		"SARVAM_API_KEY=abc123",
		"export FAKE=1",
		`QUOTED="hello world"`,
		"SINGLE='one two'",
		"EMPTY=",
		"SPACED = value with spaces ",
		"NO_EQUALS_SIGN",
	}, "\r\n")
	got := parseEnv(text)
	want := map[string]string{
		"SARVAM_API_KEY": "abc123",
		"FAKE":           "1",
		"QUOTED":         "hello world",
		"SINGLE":         "one two",
		"EMPTY":          "",
		"SPACED":         "value with spaces",
	}
	if len(got) != len(want) {
		t.Fatalf("parseEnv = %v, want %v", got, want)
	}
	for k, v := range want {
		if got[k] != v {
			t.Errorf("parseEnv[%q] = %q, want %q", k, got[k], v)
		}
	}
}

func TestLoadEnvFile(t *testing.T) {
	const key = "WB_TEST_ENV_KEY"
	_ = os.Unsetenv(key)
	t.Cleanup(func() { _ = os.Unsetenv(key) })

	path := filepath.Join(t.TempDir(), ".env")
	if err := os.WriteFile(path, []byte("# test\n"+key+"=fromfile\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	loadEnvFile(path)
	if got := os.Getenv(key); got != "fromfile" {
		t.Fatalf("env = %q, want fromfile", got)
	}

	// A real environment variable wins over the file.
	if err := os.Setenv(key, "fromenv"); err != nil {
		t.Fatal(err)
	}
	loadEnvFile(path)
	if got := os.Getenv(key); got != "fromenv" {
		t.Fatalf("env = %q, want fromenv", got)
	}

	// A missing file is fine.
	loadEnvFile(filepath.Join(t.TempDir(), "missing.env"))
}

func TestConfigError(t *testing.T) {
	if err := configError(true, ""); err != nil {
		t.Fatalf("fake mode should not need a key: %v", err)
	}
	err := configError(false, "")
	if err == nil || !strings.Contains(err.Error(), "SARVAM_API_KEY") {
		t.Fatalf("real mode without key = %v, want a clear SARVAM_API_KEY message", err)
	}
	if err := configError(false, "some-key"); err != nil {
		t.Fatalf("real mode with key = %v", err)
	}
}

func TestBrainFile(t *testing.T) {
	lvl := testBrain(t)
	if lvl.ID != 2 || lvl.Patience != 5 || lvl.TotalClues != 3 {
		t.Fatalf("brain header = id %d patience %d clues %d", lvl.ID, lvl.Patience, lvl.TotalClues)
	}
	if lvl.Lesson["en"] == "" || lvl.Lesson["hi"] != "" || lvl.Lesson["te"] != "" {
		t.Fatalf("lesson = %v", lvl.Lesson)
	}
	d := lvl.NPCs["dhanraj"]
	a := lvl.NPCs["avva"]
	if d == nil || a == nil {
		t.Fatalf("brain npcs = %v", lvl.NPCs)
	}
	if d.Part != "main" || d.Win.Move != "offer_gain" || d.Win.Offer != "fix_bridge" || d.Win.Clue != "bridge" {
		t.Fatalf("dhanraj = %+v", d)
	}
	if a.Part != "flip" || a.Win.Move != "kind_ask" || a.Win.Offer != "none" || a.Win.Clue != "" {
		t.Fatalf("avva = %+v", a)
	}
	for _, npc := range []*NPC{d, a} {
		if npc.WinLine["en"] == "" || npc.Hint["en"] == "" {
			t.Fatalf("missing English win_line or hint: %+v", npc)
		}
		if npc.WinLine["hi"] != "" || npc.WinLine["te"] != "" || npc.Hint["hi"] != "" || npc.Hint["te"] != "" {
			t.Fatalf("hi/te should stay empty for a human to write: %+v", npc)
		}
	}

	// One real Bulbul v4 Flash voice per language.
	wantVoices := map[string]map[string]string{
		"dhanraj": {"te": "tarun_te_narration", "hi": "ashok_hi_character", "en": "rustom_en_suspense"},
		"avva":    {"te": "kavitha_te_narration", "hi": "shilpa_hi_narration", "en": "chandrika_en_stories"},
	}
	for id, want := range wantVoices {
		got := lvl.NPCs[id].Voice
		for lang, speaker := range want {
			if got[lang] != speaker {
				t.Errorf("%s voice[%s] = %q, want %q", id, lang, got[lang], speaker)
			}
		}
	}

	// Fixed lines live in the brain file, English only for now.
	lineTexts := map[string]Text{
		"lost":           lvl.Lines.Lost,
		"safe":           lvl.Lines.Safe,
		"trick":          lvl.Lines.Trick,
		"avva_deal":      lvl.Lines.AvvaDeal,
		"bridge_no_clue": lvl.Lines.BridgeNoClue,
		"bridge_hint":    lvl.Lines.BridgeHint,
	}
	for name, txt := range lineTexts {
		if txt["en"] == "" {
			t.Errorf("lines.%s has no English text", name)
		}
		if txt["hi"] != "" || txt["te"] != "" {
			t.Errorf("lines.%s hi/te should stay empty for a human to write: %v", name, txt)
		}
	}
	if lvl.Lines.Lost["en"] != testLostLine || lvl.Lines.Safe["en"] != testSafeLine ||
		lvl.Lines.Trick["en"] != testTrickLine || lvl.Lines.AvvaDeal["en"] != testAvvaDealLine ||
		lvl.Lines.BridgeNoClue["en"] != testBridgeNoClue || lvl.Lines.BridgeHint["en"] != testBridgeHint {
		t.Errorf("brain lines do not match the expected English lines: %+v", lvl.Lines)
	}
}

func TestContentFile(t *testing.T) {
	raw, err := os.ReadFile(filepath.Join("..", "content", "level_02.json"))
	if err != nil {
		t.Fatalf("read content/level_02.json: %v", err)
	}
	var c struct {
		ID    int    `json:"id"`
		Mode  string `json:"mode"`
		Place string `json:"place"`
		Title Text   `json:"title"`
		Goal  Text   `json:"goal"`
		Clues []struct {
			ID   string `json:"id"`
			Spot string `json:"spot"`
			Text Text   `json:"text"`
		} `json:"clues"`
		NPCs []struct {
			ID    string `json:"id"`
			Spot  string `json:"spot"`
			Model string `json:"model"`
			Part  string `json:"part"`
			Name  string `json:"name"`
		} `json:"npcs"`
		Cutscene []struct {
			Who   string `json:"who"`
			Cam   string `json:"cam"`
			Anim  string `json:"anim"`
			Sec   int    `json:"sec"`
			Voice string `json:"voice"`
			Text  Text   `json:"text"`
		} `json:"cutscene"`
	}
	if err := json.Unmarshal(raw, &c); err != nil {
		t.Fatalf("content json: %v", err)
	}
	if c.ID != 2 || c.Mode != "easy" || c.Place != "grain_store" {
		t.Fatalf("content header = %+v", c)
	}
	for name, txt := range map[string]Text{"title": c.Title, "goal": c.Goal} {
		if txt["en"] == "" || txt["hi"] != "" || txt["te"] != "" {
			t.Fatalf("%s = %v, want English only", name, txt)
		}
	}
	if len(c.Clues) != 3 {
		t.Fatalf("clues = %d, want 3", len(c.Clues))
	}
	wantClues := []string{"carts", "bridge", "ledger"}
	for i, cl := range c.Clues {
		if cl.ID != wantClues[i] || cl.Spot != "clue_"+wantClues[i] {
			t.Fatalf("clue %d = %+v", i, cl)
		}
		if cl.Text["en"] == "" || cl.Text["hi"] != "" || cl.Text["te"] != "" {
			t.Fatalf("clue %s text = %v", cl.ID, cl.Text)
		}
	}
	if len(c.NPCs) != 2 {
		t.Fatalf("npcs = %d, want 2", len(c.NPCs))
	}
	if c.NPCs[0].ID != "dhanraj" || c.NPCs[0].Spot != "npc_dhanraj" || c.NPCs[0].Model != "merchant" || c.NPCs[0].Part != "main" || c.NPCs[0].Name != "Seth Dhanraj" {
		t.Fatalf("npc 0 = %+v", c.NPCs[0])
	}
	if c.NPCs[1].ID != "avva" || c.NPCs[1].Spot != "npc_avva" || c.NPCs[1].Model != "old_woman" || c.NPCs[1].Part != "flip" || c.NPCs[1].Name != "Avva" {
		t.Fatalf("npc 1 = %+v", c.NPCs[1])
	}

	models := []string{"hero", "farmer", "merchant", "old_woman"}
	anims := []string{"idle", "walk", "talk", "kneel", "angry", "happy", "sad", "point", "turn_away", "give"}
	cams := []string{"cam_1", "cam_2", "cam_3", "cam_4"}
	if len(c.Cutscene) != 5 {
		t.Fatalf("cutscene = %d lines, want 5", len(c.Cutscene))
	}
	for i, line := range c.Cutscene {
		if !inList(line.Who, models) {
			t.Errorf("cutscene %d who = %q is not a model name", i, line.Who)
		}
		if !inList(line.Anim, anims) {
			t.Errorf("cutscene %d anim = %q is not an animation name", i, line.Anim)
		}
		if !inList(line.Cam, cams) {
			t.Errorf("cutscene %d cam = %q is not a Level 2 marker", i, line.Cam)
		}
		if line.Sec <= 0 || line.Voice == "" {
			t.Errorf("cutscene %d missing sec or voice: %+v", i, line)
		}
		if line.Text["en"] == "" || line.Text["hi"] != "" || line.Text["te"] != "" {
			t.Errorf("cutscene %d text = %v, want English only", i, line.Text)
		}
	}

	// The public file must not give away the answers.
	text := string(raw)
	for _, secret := range []string{"By tomorrow evening", "Take it, child", "fix_bridge", "kind_ask", "offer_gain", "win_line", "secret"} {
		if strings.Contains(text, secret) {
			t.Errorf("content/level_02.json leaks %q", secret)
		}
	}
}
