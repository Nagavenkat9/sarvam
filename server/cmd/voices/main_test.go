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

	jobs, skipped := plan(lvl, dir)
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
	contentPath, voicesDir, err := findPaths()
	if err != nil {
		t.Fatal(err)
	}
	lvl, err := loadLevel(contentPath)
	if err != nil {
		t.Fatal(err)
	}
	jobs, _ := plan(lvl, voicesDir)
	if len(jobs) != 5 {
		t.Fatalf("jobs = %d, want 5 English cutscene lines", len(jobs))
	}
	wantSpeakers := []string{
		"sarang_en_narration", // farmer
		"rustom_en_suspense",  // merchant
		"sarang_en_narration", // farmer
		"rustom_en_suspense",  // merchant
		"shubh_en_narration",  // hero
	}
	for i, j := range jobs {
		if j.Lang != "en" || j.Speaker != wantSpeakers[i] {
			t.Errorf("job %d = %+v, want en with %s", i, j, wantSpeakers[i])
		}
		if j.Text == "" {
			t.Errorf("job %d has empty text", i)
		}
	}
}

func TestParseEnv(t *testing.T) {
	got := parseEnv("# comment\nSARVAM_API_KEY=abc\nexport FAKE=1\nQ=\"two words\"\n")
	if got["SARVAM_API_KEY"] != "abc" || got["FAKE"] != "1" || got["Q"] != "two words" {
		t.Fatalf("parseEnv = %v", got)
	}
}
