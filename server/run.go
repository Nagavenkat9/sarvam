package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"time"
)

// Move is one label the AI may choose for what the player did.
type Move struct {
	Name      string   `json:"name"`
	Meaning   string   `json:"meaning"`
	FakeWords []string `json:"fake_words"`
}

// Offer is one label for what the player offered.
type Offer struct {
	Name      string   `json:"name"`
	Meaning   string   `json:"meaning"`
	FakeWords []string `json:"fake_words"`
}

// Lines are the fixed replies Go uses instead of the AI's words.
// Keys are named by the brain file, for example "lost", "safe", "trick".
type Lines map[string]Text

// Level is one private brain file.
type Level struct {
	ID         int             `json:"id"`
	Patience   int             `json:"patience"`
	TotalClues int             `json:"total_clues"`
	Lesson     Text            `json:"lesson"`
	Keyterms   []string        `json:"keyterms"`
	Clues      []string        `json:"clues"`
	Puzzles    []string        `json:"puzzles"`
	Moves      []Move          `json:"moves"`
	Offers     []Offer         `json:"offers"`
	Lines      Lines           `json:"lines"`
	NPCs       map[string]*NPC `json:"npcs"`
}

// NPC is one character in the private brain file.
type NPC struct {
	Name      string   `json:"name"`
	Part      string   `json:"part"`
	Voice     Text     `json:"voice"`
	Who       string   `json:"who"`
	Want      string   `json:"want"`
	Fear      string   `json:"fear"`
	Secret    string   `json:"secret"`
	Goal      string   `json:"goal"`
	Win       WinRule  `json:"win"`
	Bad       []string `json:"bad"`
	OfferBad  bool     `json:"offer_bad"`
	OfferLine string   `json:"offer_line"`
	WinLine   Text     `json:"win_line"`
	Hint      Text     `json:"hint"`
	Fake      FakeNPC  `json:"fake"`
}

// WinRule says which label from the AI wins, and what must be done first.
type WinRule struct {
	Move        string `json:"move"`
	Offer       string `json:"offer"`
	Clue        string `json:"clue"`
	Puzzle      string `json:"puzzle"`
	MissingLine string `json:"missing_line"`
	MissingHint string `json:"missing_hint"`
}

// FakeNPC holds the English replies and move order fake mode uses for one character.
type FakeNPC struct {
	Default string            `json:"default"`
	Replies map[string]string `json:"replies"`
	Order   []string          `json:"order"`
}

// Text holds one line in each language. An empty language falls back to English.
type Text map[string]string

func (t Text) get(lang string) string {
	s, _ := pickText(t, lang)
	return s
}

// pickText returns the line and the language it is really written in.
// An empty language falls back to English.
func pickText(t Text, lang string) (string, string) {
	if v := t[lang]; v != "" {
		return v, lang
	}
	return t["en"], "en"
}

func (l *Level) moveNames() []string {
	out := make([]string, 0, len(l.Moves))
	for _, m := range l.Moves {
		out = append(out, m.Name)
	}
	return out
}

func (l *Level) offerNames() []string {
	out := make([]string, 0, len(l.Offers))
	for _, o := range l.Offers {
		out = append(out, o.Name)
	}
	return out
}

func (l *Level) hasMove(name string) bool {
	for _, m := range l.Moves {
		if m.Name == name {
			return true
		}
	}
	return false
}

func (l *Level) hasOffer(name string) bool {
	for _, o := range l.Offers {
		if o.Name == name {
			return true
		}
	}
	return false
}

func (l *Level) hasClue(id string) bool {
	return inList(id, l.Clues)
}

func (l *Level) hasPuzzle(id string) bool {
	return inList(id, l.Puzzles)
}

// Msg is one line of conversation history.
type Msg struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

// Run is one player's game.
type Run struct {
	ID       string
	Level    int
	Lang     string
	Clues    []string
	ClueSet  map[string]bool
	NPCs     map[string]*NPCState
	Puzzles  map[string]bool
	Retries  int
	Messages int
	BestLine string
	Created  time.Time
	Seen     time.Time
	talking  bool
}

// NPCState is what has happened with one character in a run.
type NPCState struct {
	Patience int
	Tries    int
	Bad      int
	Streak   int
	Won      bool
	Lost     bool
	History  []Msg
}

// loadLevels reads every level_XX.json in dir, keyed by its id.
func loadLevels(dir string) (map[int]*Level, error) {
	paths, err := filepath.Glob(filepath.Join(dir, "level_*.json"))
	if err != nil {
		return nil, err
	}
	sort.Strings(paths)
	if len(paths) == 0 {
		return nil, fmt.Errorf("no level_*.json files in %s", dir)
	}
	levels := map[int]*Level{}
	for _, path := range paths {
		lvl, err := loadLevel(path)
		if err != nil {
			return nil, err
		}
		if levels[lvl.ID] != nil {
			return nil, fmt.Errorf("%s: duplicate level id %d", path, lvl.ID)
		}
		levels[lvl.ID] = lvl
	}
	return levels, nil
}

func loadLevel(path string) (*Level, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var lvl Level
	if err := json.Unmarshal(raw, &lvl); err != nil {
		return nil, err
	}
	if err := validateLevel(&lvl, path); err != nil {
		return nil, err
	}
	return &lvl, nil
}

func validateLevel(lvl *Level, path string) error {
	if lvl.ID <= 0 || lvl.Patience <= 0 || len(lvl.NPCs) == 0 {
		return fmt.Errorf("%s: missing id, patience or npcs", path)
	}
	if lvl.TotalClues != len(lvl.Clues) {
		return fmt.Errorf("%s: total_clues is %d but there are %d clue ids", path, lvl.TotalClues, len(lvl.Clues))
	}
	if len(lvl.Keyterms) == 0 {
		return fmt.Errorf("%s: missing keyterms", path)
	}
	if len(lvl.Moves) == 0 || len(lvl.Offers) == 0 {
		return fmt.Errorf("%s: missing moves or offers", path)
	}
	seenMove := map[string]bool{}
	for _, m := range lvl.Moves {
		if m.Name == "" || m.Meaning == "" {
			return fmt.Errorf("%s: every move needs a name and a meaning", path)
		}
		if seenMove[m.Name] {
			return fmt.Errorf("%s: duplicate move %q", path, m.Name)
		}
		seenMove[m.Name] = true
	}
	if !seenMove["other"] {
		return fmt.Errorf("%s: moves must include \"other\"", path)
	}
	seenOffer := map[string]bool{}
	for _, o := range lvl.Offers {
		if o.Name == "" || o.Meaning == "" {
			return fmt.Errorf("%s: every offer needs a name and a meaning", path)
		}
		if seenOffer[o.Name] {
			return fmt.Errorf("%s: duplicate offer %q", path, o.Name)
		}
		seenOffer[o.Name] = true
	}
	if !seenOffer["none"] {
		return fmt.Errorf("%s: offers must include \"none\"", path)
	}
	for _, key := range []string{"lost", "safe", "trick"} {
		if lvl.Lines[key]["en"] == "" {
			return fmt.Errorf("%s: lines.%s needs English text", path, key)
		}
	}
	hasMain, hasFlip := false, false
	for id, npc := range lvl.NPCs {
		if npc.Name == "" {
			return fmt.Errorf("%s: npc %s has no name", path, id)
		}
		if npc.Part == "main" {
			hasMain = true
		} else if npc.Part == "flip" {
			hasFlip = true
		} else {
			return fmt.Errorf("%s: npc %s part must be main or flip", path, id)
		}
		if !seenMove[npc.Win.Move] {
			return fmt.Errorf("%s: npc %s win.move %q is not in moves", path, id, npc.Win.Move)
		}
		if npc.Win.Offer != "" && !seenOffer[npc.Win.Offer] {
			return fmt.Errorf("%s: npc %s win.offer %q is not in offers", path, id, npc.Win.Offer)
		}
		if npc.Win.Clue != "" && !lvl.hasClue(npc.Win.Clue) {
			return fmt.Errorf("%s: npc %s win.clue %q is not in clues", path, id, npc.Win.Clue)
		}
		if npc.Win.Puzzle != "" && !lvl.hasPuzzle(npc.Win.Puzzle) {
			return fmt.Errorf("%s: npc %s win.puzzle %q is not in puzzles", path, id, npc.Win.Puzzle)
		}
		if (npc.Win.Clue != "" || npc.Win.Puzzle != "") && lvl.Lines[npc.Win.MissingLine]["en"] == "" {
			return fmt.Errorf("%s: npc %s needs win.missing_line in lines", path, id)
		}
		if npc.Win.MissingLine != "" && lvl.Lines[npc.Win.MissingLine]["en"] == "" {
			return fmt.Errorf("%s: npc %s missing_line %q is not in lines", path, id, npc.Win.MissingLine)
		}
		if npc.Win.MissingHint != "" && lvl.Lines[npc.Win.MissingHint]["en"] == "" {
			return fmt.Errorf("%s: npc %s missing_hint %q is not in lines", path, id, npc.Win.MissingHint)
		}
		if npc.OfferLine != "" && lvl.Lines[npc.OfferLine]["en"] == "" {
			return fmt.Errorf("%s: npc %s offer_line %q is not in lines", path, id, npc.OfferLine)
		}
		for _, b := range npc.Bad {
			if !seenMove[b] {
				return fmt.Errorf("%s: npc %s bad move %q is not in moves", path, id, b)
			}
		}
		if npc.WinLine["en"] == "" || npc.Hint["en"] == "" {
			return fmt.Errorf("%s: npc %s needs English win_line and hint", path, id)
		}
		if npc.Voice["en"] == "" {
			return fmt.Errorf("%s: npc %s needs an English voice", path, id)
		}
		for _, m := range npc.Fake.Order {
			if !seenMove[m] {
				return fmt.Errorf("%s: npc %s fake.order move %q is not in moves", path, id, m)
			}
		}
	}
	if !hasMain || !hasFlip {
		return fmt.Errorf("%s: needs one main and one flip character", path)
	}
	return nil
}

func newRun(lvl *Level, lang string, now time.Time) *Run {
	run := &Run{
		ID:      newRunID(),
		Level:   lvl.ID,
		Lang:    lang,
		Clues:   []string{},
		ClueSet: map[string]bool{},
		NPCs:    map[string]*NPCState{},
		Puzzles: map[string]bool{},
		Created: now,
		Seen:    now,
	}
	for id := range lvl.NPCs {
		run.NPCs[id] = &NPCState{Patience: lvl.Patience}
	}
	return run
}

func (r *Run) addClue(lvl *Level, id string) {
	if !lvl.hasClue(id) || r.ClueSet[id] {
		return
	}
	r.ClueSet[id] = true
	r.Clues = append(r.Clues, id)
}

func newRunID() string {
	b := make([]byte, 4)
	if _, err := rand.Read(b); err != nil {
		return fmt.Sprintf("%08x", time.Now().UnixNano()&0xffffffff)
	}
	return hex.EncodeToString(b)
}

// cleanRunsLocked removes games idle for more than 2 hours. Call with s.mu held.
func (s *Server) cleanRunsLocked() {
	cut := s.now().Add(-2 * time.Hour)
	for id, run := range s.runs {
		if run.Seen.Before(cut) {
			delete(s.runs, id)
		}
	}
}
