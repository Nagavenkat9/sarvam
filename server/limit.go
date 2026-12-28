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
	errCreditLock = errors.New("credits file is locked")
)

const (
	creditLockStale = 10 * time.Second
	creditLockWait  = 5 * time.Second
	creditLockPoll  = 5 * time.Millisecond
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
// In real mode it takes a lock file, re-reads credits.json, adds the charge to
// the saved values and writes a temp file with the process id in its name.
// An older process can therefore never lower the saved total or today's total.
func (c *Credits) charge(cost int, lim Limits) error {
	c.mu.Lock()
	defer c.mu.Unlock()

	if c.path == "" {
		return c.chargeMemory(cost, lim)
	}

	unlock, err := acquireCreditLock(c.path)
	if err != nil {
		log.Printf("credits: lock %s: %v", c.path, err)
		return err
	}
	defer unlock()

	// Start from memory, then take the saved values if the file exists.
	total, day, today := c.total, c.day, c.today
	raw, err := os.ReadFile(c.path)
	switch {
	case err == nil:
		var f creditFile
		if err := json.Unmarshal(raw, &f); err != nil {
			log.Printf("credits: could not read %s: %v", c.path, err)
			return err
		}
		total, day, today = f.TotalPaise, f.Day, f.TodayPaise
	case errors.Is(err, os.ErrNotExist):
		// File missing while running: keep the total in memory.
	default:
		log.Printf("credits: could not read %s: %v", c.path, err)
		return err
	}

	// Never lower what this process already knows.
	if total < c.total {
		total = c.total
	}
	nowDay := c.now().Format("2006-01-02")
	if day != nowDay {
		day = nowDay
		today = 0
	}
	if c.day == nowDay && today < c.today {
		today = c.today
	}

	if total+cost > lim.TotalPaise {
		return errTotalLimit
	}
	if today+cost > lim.DayPaise {
		return errDayLimit
	}
	total += cost
	today += cost

	if err := c.writeFile(total, day, today); err != nil {
		return err
	}
	c.total, c.day, c.today = total, day, today
	return nil
}

func (c *Credits) chargeMemory(cost int, lim Limits) error {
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
	return nil
}

// acquireCreditLock makes a small lock file next to credits.json. A lock file
// older than creditLockStale is treated as left over from a crashed process.
func acquireCreditLock(path string) (func(), error) {
	lock := path + ".lock"
	deadline := time.Now().Add(creditLockWait)
	for {
		f, err := os.OpenFile(lock, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o600)
		if err == nil {
			_, _ = fmt.Fprintf(f, "%d\n", os.Getpid())
			_ = f.Close()
			return func() {
				// On Windows a lock being removed can briefly report access denied.
				for i := 0; i < 50; i++ {
					rmErr := os.Remove(lock)
					if rmErr == nil || errors.Is(rmErr, os.ErrNotExist) {
						return
					}
					time.Sleep(2 * time.Millisecond)
				}
			}, nil
		}
		// On Windows a lock being removed can briefly report access denied.
		if !errors.Is(err, os.ErrExist) && !errors.Is(err, os.ErrPermission) {
			return nil, err
		}
		info, statErr := os.Stat(lock)
		if statErr == nil && time.Since(info.ModTime()) > creditLockStale {
			_ = os.Remove(lock)
			continue
		}
		if errors.Is(statErr, os.ErrNotExist) {
			continue
		}
		if time.Now().After(deadline) {
			return nil, errCreditLock
		}
		time.Sleep(creditLockPoll)
	}
}

// writeFile writes through a temp file with the process id in its name.
func (c *Credits) writeFile(total int, day string, today int) error {
	raw, err := json.Marshal(creditFile{TotalPaise: total, Day: day, TodayPaise: today})
	if err != nil {
		return err
	}
	tmp := fmt.Sprintf("%s.%d.tmp", c.path, os.Getpid())
	if err := os.WriteFile(tmp, raw, 0o600); err != nil {
		log.Printf("credits: could not write %s: %v", tmp, err)
		return err
	}
	if err := os.Rename(tmp, c.path); err != nil {
		_ = os.Remove(tmp)
		log.Printf("credits: could not replace %s: %v", c.path, err)
		return err
	}
	return nil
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
