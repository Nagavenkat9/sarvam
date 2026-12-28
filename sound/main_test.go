package main

import (
	"encoding/binary"
	"math"
	"os"
	"path/filepath"
	"testing"
)

var requiredSounds = []string{
	"footstep_dirt_1", "footstep_dirt_2", "footstep_dirt_3", "footstep_dirt_4",
	"door_creak", "door_slide", "water_loop", "wind_loop",
	"birds_1", "birds_2", "birds_3", "hen_1", "crickets_loop",
	"lamp_out", "good_move", "bad_move", "clue_found", "seal_stamp",
	"bar_fill", "button_click", "button_hover",
	"window_open", "error", "balloon", "startup",
	"water_pour", "clay_break", "crowd_murmur", "cart_roll",
	"village_loop", "tension_loop", "menu_theme", "win_sting", "lose_sting",
}

func soundPath(def soundDef) string {
	return filepath.Join("..", "game", "audio", def.Dir, def.Name+".wav")
}

func readWAV(t *testing.T, path string) ([]int16, int) {
	t.Helper()
	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read %s: %v", path, err)
	}
	if len(raw) < 44 {
		t.Fatalf("%s is too short for a WAV header", path)
	}
	if string(raw[0:4]) != "RIFF" || string(raw[8:12]) != "WAVE" || string(raw[12:16]) != "fmt " || string(raw[36:40]) != "data" {
		t.Fatalf("%s has an unexpected WAV header", path)
	}
	format := binary.LittleEndian.Uint16(raw[20:22])
	channels := binary.LittleEndian.Uint16(raw[22:24])
	rate := binary.LittleEndian.Uint32(raw[24:28])
	bits := binary.LittleEndian.Uint16(raw[34:36])
	if format != 1 || channels != 1 || rate != 44100 || bits != 16 {
		t.Fatalf("%s format = %d ch=%d rate=%d bits=%d, want PCM mono 44100 16", path, format, channels, rate, bits)
	}
	size := int(binary.LittleEndian.Uint32(raw[40:44]))
	if size != len(raw)-44 || size%2 != 0 {
		t.Fatalf("%s data size = %d, file has %d bytes after header", path, size, len(raw)-44)
	}
	samples := make([]int16, size/2)
	for i := range samples {
		samples[i] = int16(binary.LittleEndian.Uint16(raw[44+i*2:]))
	}
	return samples, len(raw)
}

func toFloat(samples []int16) []float64 {
	x := make([]float64, len(samples))
	for i, s := range samples {
		x[i] = float64(s) / 32767
	}
	return x
}

func TestRequiredSoundsExist(t *testing.T) {
	defs := catalog()
	have := map[string]bool{}
	for _, def := range defs {
		have[def.Name] = true
	}
	for _, name := range requiredSounds {
		if !have[name] {
			t.Errorf("catalog is missing %q", name)
		}
	}
	if len(defs) != len(requiredSounds) {
		t.Errorf("catalog has %d sounds, want %d", len(defs), len(requiredSounds))
	}
	for _, def := range defs {
		path := soundPath(def)
		if _, err := os.Stat(path); err != nil {
			t.Errorf("missing file %s: %v", path, err)
		}
	}
}

func TestFormatAndLength(t *testing.T) {
	for _, def := range catalog() {
		t.Run(def.Name, func(t *testing.T) {
			samples, _ := readWAV(t, soundPath(def))
			want := len(def.Make())
			if def.Loop {
				want = seconds(def.Seconds)
			}
			if len(samples) != want {
				t.Fatalf("length = %d samples (%.3fs), want %d (%.3fs)",
					len(samples), float64(len(samples))/sampleRate, want, float64(want)/sampleRate)
			}
		})
	}
}

func TestMusicLengths(t *testing.T) {
	want := map[string]float64{
		"water_loop":   12.0,
		"village_loop": 60.0,
		"tension_loop": 45.0,
		"menu_theme":   40.0,
		"win_sting":    3.0,
		"lose_sting":   3.0,
	}
	for _, def := range catalog() {
		sec, ok := want[def.Name]
		if !ok {
			continue
		}
		samples, _ := readWAV(t, soundPath(def))
		got := float64(len(samples)) / sampleRate
		if math.Abs(got-sec) > 0.001 {
			t.Errorf("%s length = %.3fs, want %.1fs", def.Name, got, sec)
		}
	}
}

func TestPeakClippingSilenceAndLoudness(t *testing.T) {
	const maxPeak = 0.7079 // -3 dBFS
	for _, def := range catalog() {
		t.Run(def.Name, func(t *testing.T) {
			samples, _ := readWAV(t, soundPath(def))
			x := toFloat(samples)
			p := peak(x)
			r := rms(x)
			if p >= maxPeak {
				t.Errorf("peak = %.4f (%.2f dBFS), want under -3 dBFS", p, db(p))
			}
			if p < 0.05 {
				t.Errorf("peak = %.4f, file is too quiet or silent", p)
			}
			if r < 0.03 {
				t.Errorf("rms = %.4f, file is silent or nearly silent", r)
			}
			if r > 0.25 {
				t.Errorf("rms = %.4f, file is too loud", r)
			}
			if d := db(r); d < -24 || d > -17 {
				t.Errorf("rms = %.2f dBFS, want between -24 and -17 for even loudness", d)
			}
			// No clipping: no sample at the int16 rails, and a real margin below them.
			maxAbs := 0
			nonzero := 0
			for _, s := range samples {
				a := int(s)
				if a < 0 {
					a = -a
				}
				if a > maxAbs {
					maxAbs = a
				}
				if a == 32767 || s == -32768 {
					t.Fatalf("clipped sample %d", s)
				}
				if a > 100 {
					nonzero++
				}
			}
			if maxAbs >= 32767 {
				t.Errorf("max sample = %d, want below int16 full scale", maxAbs)
			}
			// Sparse sounds like bird calls have gaps, so keep this bar low.
			if float64(nonzero)/float64(len(samples)) < 0.15 {
				t.Errorf("only %.0f%% of samples are above 100, file looks mostly silent", 100*float64(nonzero)/float64(len(samples)))
			}
		})
	}
}

func TestLoopJoinsAndFades(t *testing.T) {
	for _, def := range catalog() {
		samples, _ := readWAV(t, soundPath(def))
		x := toFloat(samples)
		n := len(x)
		if def.Loop {
			join := math.Abs(x[0] - x[n-1])
			// Compare the join with normal neighbouring sample steps inside the loop.
			var sum float64
			for i := 1; i < n; i++ {
				sum += math.Abs(x[i] - x[i-1])
			}
			meanStep := sum / float64(n-1)
			t.Logf("%s loop join = %.5f, mean step = %.5f", def.Name, join, meanStep)
			if join > 0.06 {
				t.Errorf("%s loop join difference = %.5f, want <= 0.06", def.Name, join)
			}
			if join > 6*meanStep+0.003 {
				t.Errorf("%s loop join difference = %.5f is much larger than a normal step (%.5f)", def.Name, join, meanStep)
			}
			continue
		}
		// One-shots fade in and out, so the first and last samples are at zero.
		if math.Abs(x[0]) > 0.002 || math.Abs(x[n-1]) > 0.002 {
			t.Errorf("%s ends are not faded: first %.5f last %.5f", def.Name, x[0], x[n-1])
		}
	}
}

func TestFilesMatchGenerator(t *testing.T) {
	for _, def := range catalog() {
		t.Run(def.Name, func(t *testing.T) {
			want := render(def)
			samples, _ := readWAV(t, soundPath(def))
			if len(samples) != len(want) {
				t.Fatalf("file has %d samples, generator makes %d", len(samples), len(want))
			}
			for i, s := range samples {
				w := int16(math.Round(want[i] * 32767))
				if s != w {
					t.Fatalf("sample %d = %d, generator makes %d (fixed seeds changed or file is stale)", i, s, w)
				}
			}
		})
	}
}

func TestTotalSizeUnder25MB(t *testing.T) {
	var total int64
	for _, dir := range []string{
		filepath.Join("..", "game", "audio", "sfx"),
		filepath.Join("..", "game", "audio", "music"),
		".",
	} {
		err := filepath.Walk(dir, func(path string, info os.FileInfo, err error) error {
			if err != nil {
				return err
			}
			if !info.IsDir() {
				total += info.Size()
			}
			return nil
		})
		if err != nil {
			t.Fatal(err)
		}
	}
	const limit = 25 << 20
	if total >= limit {
		t.Fatalf("sound files total %d bytes (%.1f MB), want under 25 MB", total, float64(total)/(1<<20))
	}
	t.Logf("total size = %.2f MB", float64(total)/(1<<20))
}
