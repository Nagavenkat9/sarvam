package main

import (
	"bytes"
	"context"
	"sync"
	"testing"
	"time"
)

// The busy map makes sure the same line is paid for only once while it is
// still being made, and that the cache takes over after it finishes.
func TestVoicesBusyMapSharesOneCall(t *testing.T) {
	fakeWav := []byte("RIFFshared-wav")
	api := newFakeAPI(t)
	entered := make(chan struct{}, 1)
	release := make(chan struct{})
	var once sync.Once
	unblock := func() { once.Do(func() { close(release) }) }
	defer unblock()
	api.setSpeak(func(text string) (int, string) {
		entered <- struct{}{}
		<-release
		return speakOK(fakeWav)
	})
	sv := api.sarvam()
	v := newVoices(time.Now)

	id1 := v.start("Same line.", "en", "rustom_en_suspense", false, sv)
	select {
	case <-entered:
	case <-time.After(2 * time.Second):
		t.Fatal("speak was never called")
	}
	// A second request for the same line arrives while the first is in flight.
	id2 := v.start("Same line.", "en", "rustom_en_suspense", false, sv)
	if id1 == id2 {
		t.Fatalf("voice ids should differ, both were %q", id1)
	}
	unblock()

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	for _, id := range []string{id1, id2} {
		wav, ok := v.wait(ctx, id, time.Second)
		if !ok || !bytes.Equal(wav, fakeWav) {
			t.Fatalf("voice %s = %q ok=%v, want the shared wav", id, wav, ok)
		}
	}
	if _, _, speakCalls := api.counts(); speakCalls != 1 {
		t.Fatalf("speak calls = %d, want 1 while the line was being made", speakCalls)
	}

	// After it finishes, the cache serves the same line with no new call.
	id3 := v.start("Same line.", "en", "rustom_en_suspense", false, sv)
	if wav, ok := v.wait(ctx, id3, time.Second); !ok || !bytes.Equal(wav, fakeWav) {
		t.Fatalf("cached voice = %q ok=%v", wav, ok)
	}
	if _, _, speakCalls := api.counts(); speakCalls != 1 {
		t.Fatalf("speak calls after cache = %d, want 1", speakCalls)
	}

	// A different line still calls Bulbul.
	id4 := v.start("Another line.", "en", "rustom_en_suspense", false, sv)
	if _, ok := v.wait(ctx, id4, time.Second); !ok {
		t.Fatal("different line should be spoken")
	}
	if _, _, speakCalls := api.counts(); speakCalls != 2 {
		t.Fatalf("speak calls after a new line = %d, want 2", speakCalls)
	}
}

// A failed line must leave the busy map, so a later try can call Bulbul again.
func TestVoicesBusyMapClearsAfterFailure(t *testing.T) {
	api := newFakeAPI(t)
	api.setSpeak(func(text string) (int, string) {
		_, _, n := api.counts()
		if n == 1 {
			return 500, `{"error":"speak down"}`
		}
		return speakOK([]byte("RIFFok"))
	})
	sv := api.sarvam()
	v := newVoices(time.Now)
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()

	id1 := v.start("Line.", "en", "rustom_en_suspense", false, sv)
	if _, ok := v.wait(ctx, id1, time.Second); ok {
		t.Fatal("first call should fail")
	}
	id2 := v.start("Line.", "en", "rustom_en_suspense", false, sv)
	wav, ok := v.wait(ctx, id2, time.Second)
	if !ok || !bytes.Equal(wav, []byte("RIFFok")) {
		t.Fatalf("retry voice = %q ok=%v, want RIFFok", wav, ok)
	}
	if _, _, speakCalls := api.counts(); speakCalls != 2 {
		t.Fatalf("speak calls = %d, want 2", speakCalls)
	}
}
