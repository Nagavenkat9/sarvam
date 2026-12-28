package main

import (
	"os"
	"path/filepath"
	"sync"
	"testing"
	"time"
)

func TestCreditsTwoObjectsInTurn(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()
	c1, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	c2, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}

	if err := c1.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	if err := c2.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	// c1 still has 40 in memory; its next charge must read 80 from the file and add 40.
	if err := c1.charge(40, lim); err != nil {
		t.Fatal(err)
	}

	got, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 120 || got.today != 120 {
		t.Fatalf("file = total %d today %d, want 120 and 120", got.total, got.today)
	}
	if c1.total != 120 || c2.total != 80 {
		t.Fatalf("memory = c1 %d c2 %d, want 120 and 80", c1.total, c2.total)
	}
}

func TestCreditsTwoObjectsConcurrent(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()
	lim.TotalPaise = 1000000
	lim.DayPaise = 1000000
	c1, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	c2, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}

	const each = 25
	const cost = 10
	var wg sync.WaitGroup
	errs := make(chan error, each*2)
	for _, c := range []*Credits{c1, c2} {
		for i := 0; i < each; i++ {
			wg.Add(1)
			go func(c *Credits) {
				defer wg.Done()
				if err := c.charge(cost, lim); err != nil {
					errs <- err
				}
			}(c)
		}
	}
	wg.Wait()
	close(errs)
	for err := range errs {
		t.Fatalf("charge error: %v", err)
	}

	got, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	want := each * 2 * cost
	if got.total != want || got.today != want {
		t.Fatalf("file = total %d today %d, want %d and %d", got.total, got.today, want, want)
	}
	if _, err := os.Stat(path + ".lock"); !os.IsNotExist(err) {
		t.Fatalf("lock file was left behind")
	}
	if left, _ := filepath.Glob(path + ".*.tmp"); len(left) != 0 {
		t.Fatalf("temp files were left behind: %v", left)
	}
}

func TestCreditsNewDay(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()
	day1 := time.Date(2026, 12, 28, 12, 0, 0, 0, time.Local)
	day2 := day1.Add(24 * time.Hour)
	c1, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	c2, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	c1.now = func() time.Time { return day1 }
	c2.now = func() time.Time { return day1 }

	if err := c1.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	if err := c2.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	got, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 80 || got.today != 80 || got.day != "2026-12-28" {
		t.Fatalf("day 1 = total %d today %d day %q, want 80, 80, 2026-12-28", got.total, got.today, got.day)
	}

	// Next day: today resets, total keeps growing.
	c1.now = func() time.Time { return day2 }
	if err := c1.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	got, err = loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 120 || got.today != 40 || got.day != "2026-12-29" {
		t.Fatalf("day 2 = total %d today %d day %q, want 120, 40, 2026-12-29", got.total, got.today, got.day)
	}

	// The other process, still holding day 1 values in memory, charges on day 2.
	// It must add to the saved day 2 values, not lower them.
	c2.now = func() time.Time { return day2 }
	if err := c2.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	got, err = loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 160 || got.today != 80 || got.day != "2026-12-29" {
		t.Fatalf("after old process charge = total %d today %d day %q, want 160, 80, 2026-12-29", got.total, got.today, got.day)
	}
}

func TestCreditsMissingFileUsesMemory(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()
	c, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if err := c.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(path); err != nil {
		t.Fatal(err)
	}
	// File is gone while running: the total in memory is kept, not reset to zero.
	if err := c.charge(40, lim); err != nil {
		t.Fatal(err)
	}
	got, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 80 || got.today != 80 {
		t.Fatalf("after missing file = total %d today %d, want 80 and 80", got.total, got.today)
	}
}

func TestCreditsLimitsUseFreshValues(t *testing.T) {
	t.Run("total limit", func(t *testing.T) {
		path := filepath.Join(t.TempDir(), "credits.json")
		lim := defaultLimits()
		lim.TotalPaise = 80
		lim.DayPaise = 100000
		c1, _ := loadCreditsFrom(path, 0)
		c2, _ := loadCreditsFrom(path, 0)
		if err := c1.charge(40, lim); err != nil {
			t.Fatal(err)
		}
		if err := c2.charge(40, lim); err != nil {
			t.Fatal(err)
		}
		// Both objects have 40 in memory, but the file has 80.
		if err := c1.charge(40, lim); err != errTotalLimit {
			t.Fatalf("c1 over total = %v, want errTotalLimit", err)
		}
		if err := c2.charge(40, lim); err != errTotalLimit {
			t.Fatalf("c2 over total = %v, want errTotalLimit", err)
		}
		got, _ := loadCreditsFrom(path, 0)
		if got.total != 80 || got.today != 80 {
			t.Fatalf("file = total %d today %d, want 80 and 80", got.total, got.today)
		}
	})

	t.Run("daily limit", func(t *testing.T) {
		path := filepath.Join(t.TempDir(), "credits.json")
		lim := defaultLimits()
		lim.TotalPaise = 100000
		lim.DayPaise = 80
		c1, _ := loadCreditsFrom(path, 0)
		c2, _ := loadCreditsFrom(path, 0)
		if err := c1.charge(40, lim); err != nil {
			t.Fatal(err)
		}
		if err := c2.charge(40, lim); err != nil {
			t.Fatal(err)
		}
		if err := c1.charge(40, lim); err != errDayLimit {
			t.Fatalf("c1 over day = %v, want errDayLimit", err)
		}
		if err := c2.charge(40, lim); err != errDayLimit {
			t.Fatalf("c2 over day = %v, want errDayLimit", err)
		}
	})
}

func TestCreditsStaleLock(t *testing.T) {
	path := filepath.Join(t.TempDir(), "credits.json")
	lim := defaultLimits()
	c, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	lock := path + ".lock"
	if err := os.WriteFile(lock, []byte("99999\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	old := time.Now().Add(-time.Minute)
	if err := os.Chtimes(lock, old, old); err != nil {
		t.Fatal(err)
	}
	if err := c.charge(40, lim); err != nil {
		t.Fatalf("charge with stale lock: %v", err)
	}
	if _, err := os.Stat(lock); !os.IsNotExist(err) {
		t.Fatalf("stale lock file was not removed")
	}
	got, err := loadCreditsFrom(path, 0)
	if err != nil {
		t.Fatal(err)
	}
	if got.total != 40 {
		t.Fatalf("total = %d, want 40", got.total)
	}
}
