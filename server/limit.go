package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Limits are the credit limits from Person 2.md, section 10.
// Money is kept in paise (1 rupee = 100 paise).
type Limits struct {
	GameMessages int // messages in one game
	IPPerMinute  int // messages from one address in a minute
	DayPaise     int // credits in one day
	TotalPaise   int // credits in total
	MsgPaise     int // estimated cost of one message
	MaxTextRunes int // typed text length
}

func defaultLimits() Limits {
	return Limits{
		GameMessages: 40,
		IPPerMinute:  20,
		DayPaise:     500 * 100,
		TotalPaise:   2500 * 100,
		MsgPaise:     40,
		MaxTextRunes: 300,
	}
}

// limitsFromEnv reads optional DAY_RUPEES, TOTAL_RUPEES and START_PAISE.
// Rupees are converted to paise; START_PAISE is already in paise.
func limitsFromEnv() (Limits, int, error) {
	lim := defaultLimits()
	var err error
	if lim.DayPaise, err = envInt("DAY_RUPEES", lim.DayPaise/100, 100); err != nil {
		return lim, 0, err
	}
	if lim.TotalPaise, err = envInt("TOTAL_RUPEES", lim.TotalPaise/100, 100); err != nil {
		return lim, 0, err
	}
	start, err := envInt("START_PAISE", 0, 1)
	if err != nil {
		return lim, 0, err
	}
	return lim, start, nil
}

func envInt(name string, def, mult int) (int, error) {
	raw := strings.TrimSpace(os.Getenv(name))
	if raw == "" {
		return def * mult, nil
	}
	v, err := strconv.Atoi(raw)
	if err != nil || v < 0 {
		return 0, fmt.Errorf("%s must be a whole number of 0 or more, got %q", name, raw)
	}
	return v * mult, nil
}

var (
	errDayLimit   = errors.New("daily credit limit reached")
	errTotalLimit = errors.New("total credit limit reached")
)

// Credits is the running total. Real mode saves it in a small git-ignored
// file; fake mode keeps it in memory only (path is empty).
type Credits struct {
	mu    sync.Mutex
	path  string
	total int
	day   string
	today int
	now   func() time.Time
}

type creditFile struct {
	TotalPaise int    `json:"total_paise"`
	Day        string `json:"day"`
	TodayPaise int    `json:"today_paise"`
}

// newMemoryCredits is the fake-mode counter. It never reads or writes a file.
func newMemoryCredits() *Credits {
	return &Credits{now: time.Now}
}

// openCredits picks the counter for the mode. Fake mode never touches
// credits.json. Real mode loads it and uses startPaise as a floor, so a lost
// file on a host restart still counts earlier spending.
func openCredits(fake bool, path string, startPaise int) (*Credits, error) {
	if fake {
		return newMemoryCredits(), nil
	}
	return loadCreditsFrom(path, startPaise)
}

func loadCredits(path string) (*Credits, error) {
	return loadCreditsFrom(path, 0)
}

func loadCreditsFrom(path string, startPaise int) (*Credits, error) {
	c := &Credits{path: path, now: time.Now}
	raw, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		c.total = startPaise
		return c, nil
	}
	if err != nil {
		return nil, err
	}
	var f creditFile
	if err := json.Unmarshal(raw, &f); err != nil {
		return nil, err
	}
	c.total = f.TotalPaise
	if c.total < startPaise {
		c.total = startPaise
	}
	c.day = f.Day
	c.today = f.TodayPaise
	return c, nil
}

// charge adds one message's cost if both the daily and total limits allow it.
func (c *Credits) charge(cost int, lim Limits) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	today := c.now().Format("2006-01-02")
	if c.day != today {
		c.day = today
		c.today = 0
	}
	if c.total+cost > lim.TotalPaise {
		return errTotalLimit
	}
	if c.today+cost > lim.DayPaise {
		return errDayLimit
	}
	c.total += cost
	c.today += cost
	c.saveLocked()
	return nil
}

func (c *Credits) saveLocked() {
	if c.path == "" {
		return // fake mode: memory only
	}
	raw, err := json.Marshal(creditFile{TotalPaise: c.total, Day: c.day, TodayPaise: c.today})
	if err != nil {
		return
	}
	tmp := c.path + ".tmp"
	if err := os.WriteFile(tmp, raw, 0o600); err != nil {
		log.Printf("credits: could not write %s: %v", c.path, err)
		return
	}
	if err := os.Rename(tmp, c.path); err != nil {
		log.Printf("credits: could not replace %s: %v", c.path, err)
	}
}

// allowIP checks the messages-per-minute limit for one address.
func (s *Server) allowIP(ip string) bool {
	s.ipMu.Lock()
	defer s.ipMu.Unlock()
	now := s.now()
	cut := now.Add(-time.Minute)
	list := s.ips[ip]
	keep := list[:0]
	for _, t := range list {
		if t.After(cut) {
			keep = append(keep, t)
		}
	}
	if len(keep) >= s.limits.IPPerMinute {
		s.ips[ip] = keep
		return false
	}
	s.ips[ip] = append(keep, now)
	return true
}
