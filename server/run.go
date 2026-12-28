package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"time"
)

// knownClues are the three clues of Level 2. Any other clue_id is ignored.
var knownClues = []string{"carts", "bridge", "ledger"}

// Level is the private brain file for a level.
type Level struct {
	ID         int             `json:"id"`
	Patience   int             `json:"patience"`
	TotalClues int             `json:"total_clues"`
	Lesson     Text            `json:"lesson"`
	Lines      Lines           `json:"lines"`
	NPCs       map[string]*NPC `json:"npcs"`
}

// Lines are the fixed replies Go uses instead of the AI's words.
type Lines struct {
	Lost         Text `json:"lost"`
	Safe         Text `json:"safe"`
	Trick        Text `json:"trick"`
	AvvaDeal     Text `json:"avva_deal"`
	BridgeNoClue Text `json:"bridge_no_clue"`
	BridgeHint   Text `json:"bridge_hint"`
}

// NPC is one character in the private brain file.
type NPC struct {
	Part    string   `json:"part"`
	Voice   Text     `json:"voice"`
	Who     string   `json:"who"`
	Want    string   `json:"want"`
	Fear    string   `json:"fear"`
	Secret  string   `json:"secret"`
	Goal    string   `json:"goal"`
	Win     WinRule  `json:"win"`
	Bad     []string `json:"bad"`
	WinLine Text     `json:"win_line"`
	Hint    Text     `json:"hint"`
}

// WinRule says which label from the AI wins.
type WinRule struct {
	Move  string `json:"move"`
	Offer string `json:"offer"`
	Clue  string `json:"clue"`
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

func loadLevel(path string) (*Level, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var lvl Level
	if err := json.Unmarshal(raw, &lvl); err != nil {
		return nil, err
	}
	if lvl.ID == 0 || lvl.Patience <= 0 || len(lvl.NPCs) == 0 {
		return nil, fmt.Errorf("level file %s is missing id, patience or npcs", path)
	}
	if lvl.Lines.Lost["en"] == "" || lvl.Lines.Safe["en"] == "" || lvl.Lines.Trick["en"] == "" ||
		lvl.Lines.BridgeNoClue["en"] == "" || lvl.Lines.BridgeHint["en"] == "" {
		return nil, fmt.Errorf("level file %s is missing English lines", path)
	}
	return &lvl, nil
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

func (r *Run) addClue(id string) {
	known := false
	for _, c := range knownClues {
		if c == id {
			known = true
			break
		}
	}
	if !known || r.ClueSet[id] {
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
