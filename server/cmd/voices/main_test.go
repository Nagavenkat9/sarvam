package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestSpeakerFor(t *testing.T) {
	cases := []struct {
		who, lang, want string
	}{
		{"farmer", "te", "tarun_te_narration"},
		{"farmer", "hi", "mukul_hi_suspense"},
		{"farmer", "en", "sarang_en_narration"},
		{"merchant", "te", "tarun_te_narration"},
		{"merchant", "hi", "ashok_hi_character"},
		{"merchant", "en", "rustom_en_suspense"},
		{"hero", "te", "pooja_te_conversation"},
		{"hero", "hi", "shubh_hi_stories_mixed"},
		{"hero", "en", "shubh_en_narration"},
		{"clerk", "en", "shubh_en_narration"},
		{"minister", "en", "sarang_en_narration"},
		{"builder", "en", "rustom_en_suspense"},
		{"old_man", "en", "shubh_en_narration"},
		{"unknown", "te", "tarun_te_narration"},
		{"unknown", "hi", "shubh_hi_stories_mixed"},
		{"unknown", "en", "shubh_en_narration"},
	}
	for _, tc := range cases {
		if got := speakerFor(tc.who, tc.lang); got != tc.want {
			t.Errorf("speakerFor(%q, %q) = %q, want %q", tc.who, tc.lang, got, tc.want)
		}
	}
}

func TestPlanSkipsExistingAndEmptyLanguages(t *testing.T) {
	lvl := level{Cutscene: []cutsceneLine{
		{Who: "farmer", Voice: "l2_c1", Text: map[string]string{"en": "Hello", "te": "నమస్తే", "hi": ""}},
		{Who: "hero", Voice: "l2_c5", Text: map[string]string{"en": "Quiet line", "hi": "धीमी बात", "te": ""}},
	}}
	dir := t.TempDir()
	// One file already exists and must be skipped.
	existing := filepath.Join(dir, "l2_c1_en.wav")
	if err := os.WriteFile(existing, []byte("RIFF"), 0o644); err != nil {
		t.Fatal(err)
	}

	jobs, skipped := plan([]level{lvl}, dir)
	if len(skipped) != 1 || skipped[0] != existing {
		t.Fatalf("skipped = %v, want [%s]", skipped, existing)
	}
	if len(jobs) != 3 {
		t.Fatalf("jobs = %d, want 3: %+v", len(jobs), jobs)
	}
	want := []struct {
		file, speaker, lang string
	}{
		{"l2_c1_te.wav", "tarun_te_narration", "te"},
		{"l2_c5_hi.wav", "shubh_hi_stories_mixed", "hi"},
		{"l2_c5_en.wav", "shubh_en_narration", "en"},
	}
	for i, w := range want {
		j := jobs[i]
		if filepath.Base(j.Path) != w.file || j.Speaker != w.speaker || j.Lang != w.lang {
			t.Errorf("job %d = %+v, want file %s speaker %s lang %s", i, j, w.file, w.speaker, w.lang)
		}
	}
}

func TestContentLevelPlan(t *testing.T) {
	contentDir, _, err := findPaths()
	if err != nil {
		t.Fatal(err)
	}
	levels, err := loadLevels(contentDir)
	if err != nil {
		t.Fatal(err)
	}
	if len(levels) != 3 {
		t.Fatalf("levels = %d, want 3", len(levels))
	}
	// Use an empty temp folder so the real voices/ files do not hide the plan.
	jobs, _ := plan(levels, t.TempDir())
	if len(jobs) != 45 {
		t.Fatalf("jobs = %d, want 45 cutscene lines (5 per level x 3 languages)", len(jobs))
	}
	want := map[string]string{
		"l1_c1_en.wav": "shubh_en_narration",
		"l1_c2_en.wav": "sarang_en_narration",
		"l1_c3_en.wav": "shubh_en_narration",
		"l1_c4_en.wav": "sarang_en_narration",
		"l1_c5_en.wav": "shubh_en_narration",
		"l2_c1_en.wav": "sarang_en_narration",
		"l2_c2_en.wav": "rustom_en_suspense",
		"l2_c3_en.wav": "sarang_en_narration",
		"l2_c4_en.wav": "rustom_en_suspense",
		"l2_c5_en.wav": "shubh_en_narration",
		"l3_c1_en.wav": "rustom_en_suspense",
		"l3_c2_en.wav": "shubh_en_narration",
		"l3_c3_en.wav": "rustom_en_suspense",
		"l3_c4_en.wav": "shubh_en_narration",
		"l3_c5_en.wav": "shubh_en_narration",
		"l1_c1_te.wav": "tarun_te_narration",
		"l1_c2_te.wav": "tarun_te_narration",
		"l1_c3_te.wav": "tarun_te_narration",
		"l1_c4_te.wav": "tarun_te_narration",
		"l1_c5_te.wav": "pooja_te_conversation",
		"l2_c1_te.wav": "tarun_te_narration",
		"l2_c2_te.wav": "tarun_te_narration",
		"l2_c3_te.wav": "tarun_te_narration",
		"l2_c4_te.wav": "tarun_te_narration",
		"l2_c5_te.wav": "pooja_te_conversation",
		"l3_c1_te.wav": "tarun_te_narration",
		"l3_c2_te.wav": "tarun_te_narration",
		"l3_c3_te.wav": "tarun_te_narration",
		"l3_c4_te.wav": "tarun_te_narration",
		"l3_c5_te.wav": "pooja_te_conversation",
		"l1_c1_hi.wav": "shubh_hi_stories_mixed",
		"l1_c2_hi.wav": "ashok_hi_character",
		"l1_c3_hi.wav": "shubh_hi_stories_mixed",
		"l1_c4_hi.wav": "ashok_hi_character",
		"l1_c5_hi.wav": "shubh_hi_stories_mixed",
		"l2_c1_hi.wav": "mukul_hi_suspense",
		"l2_c2_hi.wav": "ashok_hi_character",
		"l2_c3_hi.wav": "mukul_hi_suspense",
		"l2_c4_hi.wav": "ashok_hi_character",
		"l2_c5_hi.wav": "shubh_hi_stories_mixed",
		"l3_c1_hi.wav": "ashok_hi_character",
		"l3_c2_hi.wav": "shubh_hi_stories_mixed",
		"l3_c3_hi.wav": "ashok_hi_character",
		"l3_c4_hi.wav": "shubh_hi_stories_mixed",
		"l3_c5_hi.wav": "shubh_hi_stories_mixed",
	}
	langCounts := map[string]int{}
	for _, j := range jobs {
		file := filepath.Base(j.Path)
		langCounts[j.Lang]++
		wantSpeaker, ok := want[file]
		if !ok || j.Speaker != wantSpeaker {
			t.Errorf("job %s = lang %s speaker %s, want %s", file, j.Lang, j.Speaker, wantSpeaker)
		}
		if j.Text == "" {
			t.Errorf("job %s has empty text", file)
		}
	}
	for _, lang := range []string{"en", "te", "hi"} {
		if langCounts[lang] != 15 {
			t.Errorf("lang %s count = %d, want 15", lang, langCounts[lang])
		}
	}
}

func TestParseEnv(t *testing.T) {
	got := parseEnv("# comment\nSARVAM_API_KEY=abc\nexport FAKE=1\nQ=\"two words\"\n")
	if got["SARVAM_API_KEY"] != "abc" || got["FAKE"] != "1" || got["Q"] != "two words" {
		t.Fatalf("parseEnv = %v", got)
	}
}
