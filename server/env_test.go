package main

import (
	"encoding/json"
	"fmt"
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

func TestListenAddr(t *testing.T) {
	t.Setenv("PORT", "")
	if got := listenAddr(); got != ":8080" {
		t.Fatalf("default listenAddr = %q, want :8080", got)
	}
	t.Setenv("PORT", "9090")
	if got := listenAddr(); got != ":9090" {
		t.Fatalf("PORT listenAddr = %q, want :9090", got)
	}
	t.Setenv("PORT", " 7001 ")
	if got := listenAddr(); got != ":7001" {
		t.Fatalf("spaced PORT listenAddr = %q, want :7001", got)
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
	if d.Name != "Seth Dhanraj" || a.Name != "Avva" {
		t.Fatalf("names = %q, %q", d.Name, a.Name)
	}
	if d.Part != "main" || d.Win.Move != "offer_gain" || d.Win.Offer != "fix_bridge" || d.Win.Clue != "bridge" || d.Win.Puzzle != "" {
		t.Fatalf("dhanraj = %+v", d)
	}
	if a.Part != "flip" || a.Win.Move != "kind_ask" || a.Win.Offer != "none" || a.Win.Clue != "" || a.Win.Puzzle != "" {
		t.Fatalf("avva = %+v", a)
	}
	if !a.OfferBad || a.OfferLine != "avva_deal" {
		t.Fatalf("avva offer rule = %+v", a)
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
		"lost":           lvl.Lines["lost"],
		"safe":           lvl.Lines["safe"],
		"trick":          lvl.Lines["trick"],
		"avva_deal":      lvl.Lines["avva_deal"],
		"bridge_no_clue": lvl.Lines["bridge_no_clue"],
		"bridge_hint":    lvl.Lines["bridge_hint"],
	}
	for name, txt := range lineTexts {
		if txt["en"] == "" {
			t.Errorf("lines.%s has no English text", name)
		}
		if txt["hi"] != "" || txt["te"] != "" {
			t.Errorf("lines.%s hi/te should stay empty for a human to write: %v", name, txt)
		}
	}
	if lvl.Lines["lost"]["en"] != testLostLine || lvl.Lines["safe"]["en"] != testSafeLine ||
		lvl.Lines["trick"]["en"] != testTrickLine || lvl.Lines["avva_deal"]["en"] != testAvvaDealLine ||
		lvl.Lines["bridge_no_clue"]["en"] != testBridgeNoClue || lvl.Lines["bridge_hint"]["en"] != testBridgeHint {
		t.Errorf("brain lines do not match the expected English lines: %+v", lvl.Lines)
	}
}

func TestAllBrainFiles(t *testing.T) {
	levels := testLevels(t)
	if len(levels) != 3 {
		t.Fatalf("loaded %d levels, want 3", len(levels))
	}
	wantPatience := map[int]int{1: 5, 2: 5, 3: 4}
	wantClues := map[int][]string{
		1: {"slope", "old_map", "seal"},
		2: {"carts", "bridge", "ledger"},
		3: {"crack", "clay", "pot"},
	}
	for id, lvl := range levels {
		if lvl.Patience != wantPatience[id] {
			t.Errorf("level %d patience = %d, want %d", id, lvl.Patience, wantPatience[id])
		}
		if lvl.TotalClues != 3 || len(lvl.Clues) != 3 {
			t.Errorf("level %d clues = %d (total %d), want 3", id, len(lvl.Clues), lvl.TotalClues)
		}
		for i, c := range wantClues[id] {
			if i >= len(lvl.Clues) || lvl.Clues[i] != c {
				t.Errorf("level %d clue %d = %v, want %s", id, i, lvl.Clues, c)
			}
		}
		if len(lvl.Keyterms) == 0 {
			t.Errorf("level %d has no keyterms", id)
		}
		if !lvl.hasMove("other") || !lvl.hasOffer("none") {
			t.Errorf("level %d must have move other and offer none", id)
		}
		for _, m := range lvl.Moves {
			if m.Name == "" || m.Meaning == "" {
				t.Errorf("level %d move %+v needs name and meaning", id, m)
			}
		}
		for _, o := range lvl.Offers {
			if o.Name == "" || o.Meaning == "" {
				t.Errorf("level %d offer %+v needs name and meaning", id, o)
			}
		}
		for _, key := range []string{"lost", "safe", "trick"} {
			if lvl.Lines[key]["en"] == "" {
				t.Errorf("level %d lines.%s has no English text", id, key)
			}
		}
		for key, txt := range lvl.Lines {
			if txt["en"] == "" {
				t.Errorf("level %d lines.%s has no English text", id, key)
			}
			if txt["hi"] != "" || txt["te"] != "" {
				t.Errorf("level %d lines.%s hi/te should stay empty: %v", id, key, txt)
			}
		}
		for npcID, npc := range lvl.NPCs {
			if npc.Name == "" {
				t.Errorf("level %d npc %s has no name", id, npcID)
			}
			for _, lang := range []string{"te", "hi", "en"} {
				if npc.Voice[lang] == "" {
					t.Errorf("level %d npc %s has no %s voice", id, npcID, lang)
				}
			}
			if !lvl.hasMove(npc.Win.Move) {
				t.Errorf("level %d npc %s win.move %q not in moves", id, npcID, npc.Win.Move)
			}
			for _, b := range npc.Bad {
				if !lvl.hasMove(b) {
					t.Errorf("level %d npc %s bad move %q not in moves", id, npcID, b)
				}
			}
			if npc.WinLine["en"] == "" || npc.Hint["en"] == "" {
				t.Errorf("level %d npc %s missing English win_line or hint", id, npcID)
			}
			if npc.WinLine["hi"] != "" || npc.WinLine["te"] != "" || npc.Hint["hi"] != "" || npc.Hint["te"] != "" {
				t.Errorf("level %d npc %s win_line/hint hi/te should stay empty", id, npcID)
			}
			if npc.Fake.Default == "" || len(npc.Fake.Replies) == 0 {
				t.Errorf("level %d npc %s needs fake replies", id, npcID)
			}
			for _, m := range npc.Fake.Order {
				if !lvl.hasMove(m) {
					t.Errorf("level %d npc %s fake order %q not in moves", id, npcID, m)
				}
			}
		}
	}

	// Level 1: hint question for Somayya after the slope clue; plain warning for the foreman.
	l1 := levels[1]
	somayya := l1.NPCs["somayya"]
	foreman := l1.NPCs["foreman"]
	if somayya == nil || foreman == nil {
		t.Fatalf("level 1 npcs = %v", l1.NPCs)
	}
	if somayya.Win.Move != "hint_question" || somayya.Win.Clue != "slope" || somayya.Win.Puzzle != "" {
		t.Errorf("somayya win = %+v", somayya.Win)
	}
	for _, bad := range []string{"correct", "take_credit", "threaten"} {
		if !inList(bad, somayya.Bad) {
			t.Errorf("somayya bad list missing %q: %v", bad, somayya.Bad)
		}
	}
	if foreman.Win.Move != "warn_plainly" || foreman.Win.Clue != "" || foreman.Win.Puzzle != "" {
		t.Errorf("foreman win = %+v", foreman.Win)
	}
	if !inList("hint_question", foreman.Bad) || inList("warn_plainly", foreman.Bad) {
		t.Errorf("foreman bad list = %v, want hint_question bad and warn_plainly good", foreman.Bad)
	}

	// Level 3: Karim needs the clay_gate puzzle; Tatayya needs words, not looking.
	l3 := levels[3]
	karim := l3.NPCs["karim"]
	tatayya := l3.NPCs["tatayya"]
	if karim == nil || tatayya == nil {
		t.Fatalf("level 3 npcs = %v", l3.NPCs)
	}
	if karim.Win.Move != "ask_to_look" || karim.Win.Puzzle != "clay_gate" || karim.Win.MissingLine != "look_first" {
		t.Errorf("karim win = %+v", karim.Win)
	}
	if l3.Lines["look_first"]["en"] != "Look at what?" {
		t.Errorf("look_first = %q, want Look at what?", l3.Lines["look_first"]["en"])
	}
	for _, bad := range []string{"argue", "insult", "quote_expert"} {
		if !inList(bad, karim.Bad) {
			t.Errorf("karim bad list missing %q: %v", bad, karim.Bad)
		}
	}
	if tatayya.Win.Move != "explain" || !inList("ask_to_look", tatayya.Bad) {
		t.Errorf("tatayya win/bad = %+v / %v", tatayya.Win, tatayya.Bad)
	}
	if l3.Lesson["en"] != "Proof beats argument, if the other person can see the proof." {
		t.Errorf("level 3 lesson = %q", l3.Lesson["en"])
	}
}

type contentFile struct {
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

func loadContent(t *testing.T, id int) (contentFile, string) {
	t.Helper()
	path := filepath.Join("..", "content", fmt.Sprintf("level_%02d.json", id))
	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read %s: %v", path, err)
	}
	var c contentFile
	if err := json.Unmarshal(raw, &c); err != nil {
		t.Fatalf("content json %s: %v", path, err)
	}
	return c, string(raw)
}

func TestContentFiles(t *testing.T) {
	models := []string{"hero", "farmer", "merchant", "old_woman", "minister", "clerk", "foreman", "builder", "old_man"}
	anims := []string{"idle", "walk", "talk", "kneel", "angry", "happy", "sad", "point", "turn_away", "give"}
	cams := []string{"cam_1", "cam_2", "cam_3", "cam_4"}

	want := map[int]struct {
		mode, place string
		clues       []string
		npcs        [2]string
		models      [2]string
		names       [2]string
		secrets     []string
	}{
		1: {
			mode: "easy", place: "records_office",
			clues:   []string{"slope", "old_map", "seal"},
			npcs:    [2]string{"somayya", "foreman"},
			models:  [2]string{"minister", "foreman"},
			names:   [2]string{"Minister Somayya", "Foreman"},
			secrets: []string{"The old maps... yes", "hint_question", "warn_plainly", "take_credit", "slope_missing", "win_line", "secret"},
		},
		2: {
			mode: "easy", place: "grain_store",
			clues:   []string{"carts", "bridge", "ledger"},
			npcs:    [2]string{"dhanraj", "avva"},
			models:  [2]string{"merchant", "old_woman"},
			names:   [2]string{"Seth Dhanraj", "Avva"},
			secrets: []string{"By tomorrow evening", "Take it, child", "fix_bridge", "kind_ask", "offer_gain", "win_line", "secret"},
		},
		3: {
			mode: "medium", place: "canal_gate",
			clues:   []string{"crack", "clay", "pot"},
			npcs:    [2]string{"karim", "tatayya"},
			models:  [2]string{"builder", "old_man"},
			names:   [2]string{"Ustad Karim", "Tatayya"},
			secrets: []string{"That is my gate", "I see it now", "ask_to_look", "quote_expert", "clay_gate", "look_first", "win_line", "secret"},
		},
	}

	for id := 1; id <= 3; id++ {
		w := want[id]
		c, raw := loadContent(t, id)
		if c.ID != id || c.Mode != w.mode || c.Place != w.place {
			t.Errorf("level %d header = id %d mode %q place %q", id, c.ID, c.Mode, c.Place)
		}
		for name, txt := range map[string]Text{"title": c.Title, "goal": c.Goal} {
			if txt["en"] == "" || txt["hi"] != "" || txt["te"] != "" {
				t.Errorf("level %d %s = %v, want English only", id, name, txt)
			}
		}
		if len(c.Clues) != 3 {
			t.Fatalf("level %d clues = %d, want 3", id, len(c.Clues))
		}
		for i, cl := range c.Clues {
			if cl.ID != w.clues[i] || cl.Spot != "clue_"+w.clues[i] {
				t.Errorf("level %d clue %d = %+v", id, i, cl)
			}
			if cl.Text["en"] == "" || cl.Text["hi"] != "" || cl.Text["te"] != "" {
				t.Errorf("level %d clue %s text = %v, want English only", id, cl.ID, cl.Text)
			}
		}
		if len(c.NPCs) != 2 {
			t.Fatalf("level %d npcs = %d, want 2", id, len(c.NPCs))
		}
		for i, npc := range c.NPCs {
			wantPart := "main"
			if i == 1 {
				wantPart = "flip"
			}
			if npc.ID != w.npcs[i] || npc.Spot != "npc_"+w.npcs[i] || npc.Model != w.models[i] || npc.Part != wantPart || npc.Name != w.names[i] {
				t.Errorf("level %d npc %d = %+v", id, i, npc)
			}
		}
		if len(c.Cutscene) < 4 || len(c.Cutscene) > 5 {
			t.Errorf("level %d cutscene = %d lines, want 4 or 5", id, len(c.Cutscene))
		}
		seenVoice := map[string]bool{}
		for i, line := range c.Cutscene {
			if !inList(line.Who, models) {
				t.Errorf("level %d cutscene %d who = %q is not a model name", id, i, line.Who)
			}
			if !inList(line.Anim, anims) {
				t.Errorf("level %d cutscene %d anim = %q is not an animation name", id, i, line.Anim)
			}
			if !inList(line.Cam, cams) {
				t.Errorf("level %d cutscene %d cam = %q is not cam_1 to cam_4", id, i, line.Cam)
			}
			if line.Sec <= 0 || line.Voice == "" {
				t.Errorf("level %d cutscene %d missing sec or voice: %+v", id, i, line)
			}
			if seenVoice[line.Voice] {
				t.Errorf("level %d cutscene %d repeats voice %q", id, i, line.Voice)
			}
			seenVoice[line.Voice] = true
			if line.Text["en"] == "" || line.Text["hi"] != "" || line.Text["te"] != "" {
				t.Errorf("level %d cutscene %d text = %v, want English only", id, i, line.Text)
			}
			if n := len(strings.Fields(line.Text["en"])); n > 15 {
				t.Errorf("level %d cutscene %d has %d words, max 15: %q", id, i, n, line.Text["en"])
			}
		}
		for _, secret := range w.secrets {
			if strings.Contains(raw, secret) {
				t.Errorf("content/level_0%d.json leaks %q", id, secret)
			}
		}
	}
}
