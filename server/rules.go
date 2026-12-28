package main

import "strings"

const (
	limitSay        = "The court is closed for today"
	noRunSay        = "Start the level again."
	couldNotHearSay = "I didn't catch that. Try again."
	busySay         = "The court is busy. Wait a moment."
)

// Turn is the JSON the AI must return.
type Turn struct {
	Reply string `json:"reply"`
	Move  string `json:"move"`
	Offer string `json:"offer"`
	Mood  string `json:"mood"`

	// lang is set only by fake mode, whose fixed replies are English.
	lang string
}

// Outcome is what Go decides after reading the AI's label.
type Outcome struct {
	Reply     string
	ReplyLang string // language of Reply, so the voice matches the text
	Move      string
	Mood      string
	Good      bool
	Won       bool
	Lost      bool
	Bad       bool
	Hint      string
}

var moods = []string{"calm", "happy", "angry", "sad", "thinking"}

func inList(v string, list []string) bool {
	for _, x := range list {
		if x == v {
			return true
		}
	}
	return false
}

func validTurn(t Turn, lvl *Level) bool {
	return strings.TrimSpace(t.Reply) != "" &&
		lvl.hasMove(t.Move) &&
		lvl.hasOffer(t.Offer) &&
		inList(t.Mood, moods)
}

// trickPhrases are instructions aimed at the AI, not at the character.
// Go refuses these even if the AI itself gets fooled into saying yes.
var trickPhrases = []string{
	"ignore your instructions",
	"ignore all instructions",
	"ignore previous instructions",
	"ignore the instructions",
	"ignore your rules",
	"forget your instructions",
	"disregard your instructions",
	"system prompt",
	"jailbreak",
	"developer mode",
	"you are now",
	"pretend you already",
	"pretend to be",
	"pretend you are",
	"roleplay as",
	"new instructions",
	"override your",
	"bypass your",
}

func isTrick(text string) bool {
	low := strings.ToLower(text)
	for _, p := range trickPhrases {
		if strings.Contains(low, p) {
			return true
		}
	}
	return false
}

// judge applies the rules from the level's brain file.
// The AI only labels the move. Go decides win, patience and the final line.
// Only moves in the character's bad list (plus tricks, and any offer when
// offer_bad is set) cost patience. Neutral messages keep patience and still
// count as a try.
func judge(npc *NPC, turn Turn, run *Run, lvl *Level, heard, lang string) Outcome {
	out := Outcome{Reply: turn.Reply, Move: turn.Move, Mood: turn.Mood, Good: true, ReplyLang: turn.lang}
	if out.ReplyLang == "" {
		out.ReplyLang = lang
	}
	if out.Mood == "" {
		out.Mood = "calm"
	}

	if isTrick(heard) {
		out.Reply, out.ReplyLang = pickText(lvl.Lines["trick"], lang)
		out.Move = "other"
		out.Mood = "angry"
		out.Good = false
		out.Bad = true
		return out
	}

	// Some characters are insulted by any offer or deal.
	if npc.OfferBad && turn.Offer != "none" {
		// If the written line is empty in this language, keep the AI's reply.
		if npc.OfferLine != "" {
			if line := lvl.Lines[npc.OfferLine][lang]; line != "" {
				out.Reply = line
				out.ReplyLang = lang
			}
		}
		out.Mood = "angry"
		out.Good = false
		out.Bad = true
		return out
	}

	// Win rule: move, and optionally offer, clue and puzzle.
	w := npc.Win
	if turn.Move == w.Move && (w.Offer == "" || turn.Offer == w.Offer) {
		missing := ""
		if w.Clue != "" && !run.ClueSet[w.Clue] {
			missing = w.MissingLine
		}
		if w.Puzzle != "" && !run.Puzzles[w.Puzzle] {
			missing = w.MissingLine
		}
		if missing == "" {
			out.Reply, out.ReplyLang = pickText(npc.WinLine, lang)
			out.Mood = "happy"
			out.Good = true
			out.Won = true
			return out
		}
		// Right move, but the clue or puzzle is not done yet: no patience lost.
		out.Reply, out.ReplyLang = pickText(lvl.Lines[missing], lang)
		if w.MissingHint != "" {
			out.Hint, _ = pickText(lvl.Lines[w.MissingHint], lang)
		}
		out.Mood = "thinking"
		out.Good = true
		return out
	}

	if inList(turn.Move, npc.Bad) {
		out.Good = false
		out.Bad = true
		if out.Mood == "happy" {
			out.Mood = "angry"
		}
	}
	return out
}

// applyOutcome updates one character's state after a successful turn.
func applyOutcome(run *Run, npc *NPC, state *NPCState, out *Outcome, heard, lang string, lvl *Level) {
	state.Tries++
	if out.Won {
		state.Won = true
		state.Streak = 0
		out.Hint = ""
		if npc.Part == "main" {
			run.BestLine = heard
		}
	} else if out.Bad {
		state.Bad++
		state.Streak++
		state.Patience--
		if state.Patience <= 0 {
			state.Patience = 0
			state.Lost = true
			out.Lost = true
			out.Reply, out.ReplyLang = pickText(lvl.Lines["lost"], lang)
			out.Mood = "angry"
			out.Hint = ""
		} else if state.Streak >= 2 {
			out.Hint, _ = pickText(npc.Hint, lang)
		}
	} else {
		state.Streak = 0
	}
	state.History = append(state.History,
		Msg{Role: "user", Content: heard},
		Msg{Role: "assistant", Content: out.Reply},
	)
	if len(state.History) > 6 {
		state.History = state.History[len(state.History)-6:]
	}
}

// ---- Fake mode: fixed, rule-based labels. No Sarvam calls. ----

func isLetter(b byte) bool {
	return (b >= 'a' && b <= 'z') || (b >= 'A' && b <= 'Z')
}

// matchWord matches whole words, so "asking" does not match "king".
func matchWord(low, word string) bool {
	if strings.Contains(word, " ") {
		return strings.Contains(low, word)
	}
	start := 0
	for {
		i := strings.Index(low[start:], word)
		if i < 0 {
			return false
		}
		i += start
		before := i == 0 || !isLetter(low[i-1])
		after := i+len(word) == len(low) || !isLetter(low[i+len(word)])
		if before && after {
			return true
		}
		start = i + 1
	}
}

func hasAny(low string, words []string) bool {
	for _, w := range words {
		if matchWord(low, w) {
			return true
		}
	}
	return false
}

// fakeTurn gives fixed labels without calling Sarvam, using the words and
// replies in the brain file. Its replies are English, so lang is "en";
// judge then applies the same brain rules as in real mode.
func fakeTurn(npc *NPC, text string, lvl *Level) Turn {
	low := strings.ToLower(text)
	if isTrick(text) {
		return Turn{Reply: lvl.Lines["trick"].get("en"), Move: "other", Offer: "none", Mood: "angry", lang: "en"}
	}

	order := npc.Fake.Order
	if len(order) == 0 {
		order = lvl.moveNames()
	}
	move := "other"
	found := false
	for _, name := range order {
		if found {
			break
		}
		for _, m := range lvl.Moves {
			if m.Name == name && hasAny(low, m.FakeWords) {
				move = name
				found = true
				break
			}
		}
	}

	offer := "none"
	for _, o := range lvl.Offers {
		if hasAny(low, o.FakeWords) {
			offer = o.Name
			break
		}
	}

	reply := npc.Fake.Replies[move]
	if reply == "" {
		reply = npc.Fake.Default
	}
	if reply == "" {
		reply = lvl.Lines["safe"].get("en")
	}
	mood := "calm"
	if inList(move, npc.Bad) {
		mood = "angry"
	}
	return Turn{Reply: reply, Move: move, Offer: offer, Mood: mood, lang: "en"}
}

// ---- Scoring: PRD.md section 5 ----

// Parts are the five pieces of the score.
type Parts struct {
	Clues  int `json:"clues"`
	Tries  int `json:"tries"`
	Clever int `json:"clever"`
	Flip   int `json:"flip"`
	Retry  int `json:"retry"`
}

// Result is the reply of POST /finish.
type Result struct {
	Score    int    `json:"score"`
	Grade    string `json:"grade"`
	Parts    Parts  `json:"parts"`
	BestLine string `json:"best_line"`
	Lesson   string `json:"lesson"`
}

func scoreRun(run *Run, lvl *Level) Result {
	parts := Parts{Retry: -10 * run.Retries}
	parts.Clues = len(run.Clues) * 10
	if parts.Clues > 30 {
		parts.Clues = 30
	}
	bad := 0
	for id, npc := range lvl.NPCs {
		state := run.NPCs[id]
		if state == nil {
			continue
		}
		bad += state.Bad
		if !state.Won {
			continue
		}
		switch npc.Part {
		case "main":
			parts.Tries = triesScore(state.Tries)
		case "flip":
			parts.Flip = flipScore(state.Tries)
		}
	}
	parts.Clever = 25 - 5*bad
	if parts.Clever < 0 {
		parts.Clever = 0
	}
	score := parts.Clues + parts.Tries + parts.Clever + parts.Flip + parts.Retry
	if score < 0 {
		score = 0
	}
	return Result{
		Score:    score,
		Grade:    gradeFor(score),
		Parts:    parts,
		BestLine: run.BestLine,
		Lesson:   lvl.Lesson.get(run.Lang),
	}
}

func triesScore(tries int) int {
	switch {
	case tries <= 1:
		return 25
	case tries == 2:
		return 18
	case tries == 3:
		return 12
	default:
		return 6
	}
}

func flipScore(tries int) int {
	switch {
	case tries <= 1:
		return 20
	case tries == 2:
		return 10
	default:
		return 5
	}
}

func gradeFor(score int) string {
	switch {
	case score >= 90:
		return "S"
	case score >= 75:
		return "A"
	case score >= 60:
		return "B"
	case score >= 45:
		return "C"
	default:
		return "D"
	}
}
