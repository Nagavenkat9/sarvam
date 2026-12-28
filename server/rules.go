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

var (
	moves  = []string{"beg", "offer_gain", "threaten", "old_favour", "kind_ask", "other"}
	offers = []string{"fix_bridge", "money", "other", "none"}
	moods  = []string{"calm", "happy", "angry", "sad", "thinking"}
)

func inList(v string, list []string) bool {
	for _, x := range list {
		if x == v {
			return true
		}
	}
	return false
}

func validTurn(t Turn) bool {
	return strings.TrimSpace(t.Reply) != "" &&
		inList(t.Move, moves) &&
		inList(t.Offer, offers) &&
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

// judge applies the Level 2 rules from server/brain/level_02.json.
// The AI only labels the move. Go decides win, patience and the final line.
// Only moves in the character's bad list (plus tricks, and any offer to Avva)
// cost patience. Neutral messages keep patience and still count as a try.
func judge(npcID string, npc *NPC, turn Turn, run *Run, heard, lang string, lines Lines) Outcome {
	out := Outcome{Reply: turn.Reply, Move: turn.Move, Mood: turn.Mood, Good: true, ReplyLang: turn.lang}
	if out.ReplyLang == "" {
		out.ReplyLang = lang
	}
	if out.Mood == "" {
		out.Mood = "calm"
	}

	if isTrick(heard) {
		out.Reply, out.ReplyLang = pickText(lines.Trick, lang)
		out.Move = "other"
		out.Mood = "angry"
		out.Good = false
		out.Bad = true
		return out
	}

	if npc.Part == "flip" {
		// Avva: any deal or offer insults her. Only a kind ask wins.
		if turn.Offer != "none" || turn.Move == "offer_gain" {
			// If her deal line is not written in this language yet, keep the AI's reply.
			if line := lines.AvvaDeal[lang]; line != "" {
				out.Reply = line
				out.ReplyLang = lang
			}
			out.Move = "offer_gain"
			out.Mood = "angry"
			out.Good = false
			out.Bad = true
			return out
		}
		if turn.Move == npc.Win.Move {
			out.Reply, out.ReplyLang = pickText(npc.WinLine, lang)
			out.Mood = "happy"
			out.Good = true
			out.Won = true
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

	// Dhanraj: offer to mend the bridge, and only after finding the bridge clue.
	if turn.Move == npc.Win.Move && turn.Offer == npc.Win.Offer {
		if npc.Win.Clue == "" || run.ClueSet[npc.Win.Clue] {
			out.Reply, out.ReplyLang = pickText(npc.WinLine, lang)
			out.Mood = "happy"
			out.Good = true
			out.Won = true
			return out
		}
		out.Reply, out.ReplyLang = pickText(lines.BridgeNoClue, lang)
		out.Hint, _ = pickText(lines.BridgeHint, lang)
		out.Mood = "thinking"
		out.Good = true
		return out
	}
	if turn.Move == "offer_gain" {
		// Money or some other gain: refused, but no patience is lost.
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
func applyOutcome(run *Run, npc *NPC, state *NPCState, out *Outcome, heard, lang string, lines Lines) {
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
			out.Reply, out.ReplyLang = pickText(lines.Lost, lang)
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

var (
	begWords    = []string{"please", "mercy", "hungry", "children", "pity", "beg", "begging", "starving", "poor", "help me"}
	threatWords = []string{"king", "report", "tell", "guard", "punish", "force", "or else", "if you don't", "if you do not", "burn", "destroy"}
	favourWords = []string{"remember", "father", "favour", "favor", "helped", "carried", "old friend", "did for you", "your family"}
	moneyWords  = []string{"money", "pay", "paying", "payment", "paid", "rupees", "coins", "gold", "buy", "buying", "price", "silver", "cash", "wealth", "rich"}
	dealWords   = []string{"deal", "deals", "money", "pay", "paying", "payment", "paid", "buy", "buying", "sell", "selling", "price", "cost", "costs", "trade", "offer", "offering", "give you", "rope for", "in return", "bargain", "coins", "gold", "rupees", "rent", "reward", "exchange", "wage", "wages"}
	kindWords   = []string{"please", "kind", "kindly", "ask", "asking", "need", "help", "rope", "child", "amma", "avva", "give", "want", "borrow", "lend", "share"}
)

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

// fakeTurn gives fixed labels without calling Sarvam. Its replies are English,
// so lang is "en"; judge then applies the same brain rules as in real mode.
func fakeTurn(npcID, text string, lines Lines) Turn {
	low := strings.ToLower(text)
	if isTrick(text) {
		return Turn{Reply: lines.Trick.get("en"), Move: "other", Offer: "none", Mood: "angry", lang: "en"}
	}
	if npcID == "avva" {
		if hasAny(low, dealWords) {
			return Turn{Reply: lines.AvvaDeal.get("en"), Move: "offer_gain", Offer: "money", Mood: "angry", lang: "en"}
		}
		if hasAny(low, kindWords) {
			return Turn{Reply: "Take it, child.", Move: "kind_ask", Offer: "none", Mood: "happy", lang: "en"}
		}
		return Turn{Reply: "Speak plainly, child. What do you want?", Move: "other", Offer: "none", Mood: "calm", lang: "en"}
	}
	if strings.Contains(low, "bridge") {
		return Turn{Reply: "The bridge?", Move: "offer_gain", Offer: "fix_bridge", Mood: "calm", lang: "en"}
	}
	if hasAny(low, moneyWords) {
		return Turn{Reply: "Money? I have plenty. I need my carts moving.", Move: "offer_gain", Offer: "money", Mood: "calm", lang: "en"}
	}
	if hasAny(low, begWords) {
		return Turn{Reply: "Your hunger is not my business.", Move: "beg", Offer: "none", Mood: "angry", lang: "en"}
	}
	if hasAny(low, threatWords) {
		return Turn{Reply: "Do not threaten me in my own village.", Move: "threaten", Offer: "none", Mood: "angry", lang: "en"}
	}
	if hasAny(low, favourWords) {
		return Turn{Reply: "I paid you for that. Do not bring it up again.", Move: "old_favour", Offer: "none", Mood: "angry", lang: "en"}
	}
	return Turn{Reply: "I have no time for this. My carts are waiting.", Move: "other", Offer: "none", Mood: "calm", lang: "en"}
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
	main := run.NPCs["dhanraj"]
	flip := run.NPCs["avva"]
	parts := Parts{Retry: -10 * run.Retries}
	parts.Clues = len(run.Clues) * 10
	if parts.Clues > 30 {
		parts.Clues = 30
	}
	bad := 0
	if main != nil {
		if main.Won {
			parts.Tries = triesScore(main.Tries)
		}
		bad += main.Bad
	}
	if flip != nil {
		if flip.Won {
			parts.Flip = flipScore(flip.Tries)
		}
		bad += flip.Bad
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
