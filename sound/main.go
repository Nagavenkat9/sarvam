// Command sound writes every sound effect and music loop for WHO BROKE YOU.
// All audio is made by calculation with the Go standard library: 44.1 kHz,
// 16-bit, mono. Fixed seeds make every run identical.
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"path/filepath"
)

const (
	sampleRate  = 44100
	targetRMS   = 0.10 // about -20 dBFS
	peakCeiling = 0.66 // about -3.6 dBFS, safely under -3 dB
)

type soundDef struct {
	Name     string
	Dir      string // "sfx" or "music"
	Loop     bool
	Seconds  float64
	LoopFade float64 // crossfade seconds for loops
	FadeIn   float64 // seconds, non-loops
	FadeOut  float64 // seconds, non-loops
	Make     func() []float64
}

func catalog() []soundDef {
	return []soundDef{
		// Footsteps and doors
		{Name: "footstep_dirt_1", Dir: "sfx", Seconds: 0.22, Make: func() []float64 { return footstepDirt(101) }},
		{Name: "footstep_dirt_2", Dir: "sfx", Seconds: 0.22, Make: func() []float64 { return footstepDirt(102) }},
		{Name: "footstep_dirt_3", Dir: "sfx", Seconds: 0.22, Make: func() []float64 { return footstepDirt(103) }},
		{Name: "footstep_dirt_4", Dir: "sfx", Seconds: 0.22, Make: func() []float64 { return footstepDirt(104) }},
		{Name: "door_creak", Dir: "sfx", Seconds: 0.9, Make: doorCreak},
		{Name: "door_slide", Dir: "sfx", Seconds: 0.8, Make: doorSlide},

		// Loops
		{Name: "water_loop", Dir: "sfx", Loop: true, Seconds: 12.0, LoopFade: 0.25, Make: waterLoop},
		{Name: "wind_loop", Dir: "sfx", Loop: true, Seconds: 10.0, LoopFade: 0.5, Make: windLoop},
		{Name: "crickets_loop", Dir: "sfx", Loop: true, Seconds: 6.0, LoopFade: 0.2, Make: cricketsLoop},

		// Animals
		{Name: "birds_1", Dir: "sfx", Seconds: 0.9, Make: func() []float64 { return birdCall(401, 3, 2800) }},
		{Name: "birds_2", Dir: "sfx", Seconds: 0.9, Make: func() []float64 { return birdCall(402, 4, 3400) }},
		{Name: "birds_3", Dir: "sfx", Seconds: 0.9, Make: func() []float64 { return birdCall(403, 2, 2400) }},
		{Name: "hen_1", Dir: "sfx", Seconds: 0.7, Make: henCluck},

		// Game feedback
		{Name: "lamp_out", Dir: "sfx", Seconds: 0.5, Make: lampOut},
		{Name: "good_move", Dir: "sfx", Seconds: 0.9, Make: goodMove},
		{Name: "bad_move", Dir: "sfx", Seconds: 0.55, Make: badMove},
		{Name: "clue_found", Dir: "sfx", Seconds: 1.0, Make: clueFound},
		{Name: "seal_stamp", Dir: "sfx", Seconds: 0.65, Make: sealStamp},
		{Name: "bar_fill", Dir: "sfx", Seconds: 0.3, Make: barFill},
		{Name: "button_click", Dir: "sfx", Seconds: 0.07, Make: buttonClick},
		{Name: "button_hover", Dir: "sfx", Seconds: 0.06, Make: buttonHover},

		// VeerOS desktop sounds
		{Name: "window_open", Dir: "sfx", Seconds: 0.38, Make: windowOpen},
		{Name: "error", Dir: "sfx", Seconds: 0.5, Make: errorDing},
		{Name: "balloon", Dir: "sfx", Seconds: 0.28, Make: balloonPop},
		{Name: "startup", Dir: "sfx", Seconds: 2.4, FadeIn: 0.01, FadeOut: 0.5, Make: startupChime},

		// Level 3 and village
		{Name: "water_pour", Dir: "sfx", Seconds: 1.2, Make: waterPour},
		{Name: "clay_break", Dir: "sfx", Seconds: 0.55, Make: clayBreak},
		{Name: "crowd_murmur", Dir: "sfx", Seconds: 5.0, Make: crowdMurmur},
		{Name: "cart_roll", Dir: "sfx", Seconds: 2.0, Make: cartRoll},

		// Music
		{Name: "village_loop", Dir: "music", Loop: true, Seconds: 60.0, LoopFade: 0.5, Make: villageLoop},
		{Name: "tension_loop", Dir: "music", Loop: true, Seconds: 45.0, LoopFade: 0.5, Make: tensionLoop},
		{Name: "menu_theme", Dir: "music", Seconds: 40.0, FadeIn: 0.3, FadeOut: 0.8, Make: menuTheme},
		{Name: "win_sting", Dir: "music", Seconds: 3.0, FadeIn: 0.005, FadeOut: 0.4, Make: winSting},
		{Name: "lose_sting", Dir: "music", Seconds: 3.0, FadeIn: 0.005, FadeOut: 0.6, Make: loseSting},
	}
}

func main() {
	root := findRoot()
	for _, def := range catalog() {
		dir := filepath.Join(root, "game", "audio", def.Dir)
		if err := os.MkdirAll(dir, 0o755); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		x := render(def)
		path := filepath.Join(dir, def.Name+".wav")
		if err := writeWAV(path, x); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		fmt.Printf("%-22s %6.2fs  peak %6.2f dBFS  rms %6.2f dBFS\n",
			def.Name+".wav", float64(len(x))/sampleRate, db(peak(x)), db(rms(x)))
	}
}

// findRoot works from the repo root or from sound/.
func findRoot() string {
	for _, dir := range []string{".", ".."} {
		if _, err := os.Stat(filepath.Join(dir, "game")); err == nil {
			return dir
		}
	}
	return "."
}

func render(def soundDef) []float64 {
	x := def.Make()
	if def.Loop {
		n := seconds(def.Seconds)
		fade := seconds(def.LoopFade)
		x = loopify(x, n, fade)
		x = rotateToQuietJoin(x)
		normalize(x)
		return x
	}
	normalize(x)
	in := def.FadeIn
	if in <= 0 {
		in = 0.003
	}
	out := def.FadeOut
	if out <= 0 {
		out = 0.02
	}
	fadeEdges(x, in, out)
	return x
}

// normalize removes DC, sets the RMS to targetRMS, and keeps peaks under
// peakCeiling with a soft limiter so loudness stays even across files.
func normalize(x []float64) {
	if len(x) == 0 {
		return
	}
	var mean float64
	for _, v := range x {
		mean += v
	}
	mean /= float64(len(x))
	for i := range x {
		x[i] -= mean
	}
	scaleRMS(x, targetRMS)
	for i := 0; i < 4; i++ {
		if peak(x) <= peakCeiling {
			break
		}
		for j, v := range x {
			x[j] = peakCeiling * math.Tanh(v/peakCeiling)
		}
		scaleRMS(x, targetRMS)
	}
	if p := peak(x); p > peakCeiling {
		g := peakCeiling / p
		for i := range x {
			x[i] *= g
		}
	}
}

func scaleRMS(x []float64, target float64) {
	r := rms(x)
	if r == 0 {
		return
	}
	g := target / r
	for i := range x {
		x[i] *= g
	}
}

func rms(x []float64) float64 {
	if len(x) == 0 {
		return 0
	}
	var sum float64
	for _, v := range x {
		sum += v * v
	}
	return math.Sqrt(sum / float64(len(x)))
}

func peak(x []float64) float64 {
	var p float64
	for _, v := range x {
		if a := math.Abs(v); a > p {
			p = a
		}
	}
	return p
}

func db(v float64) float64 {
	if v <= 0 {
		return -120
	}
	return 20 * math.Log10(v)
}

// loopify crossfades the extra tail of x into its head, so the last sample
// joins the first sample the same way neighbouring samples join inside x.
func loopify(x []float64, n, fade int) []float64 {
	out := make([]float64, n)
	for i := 0; i < fade; i++ {
		t := float64(i) / float64(fade)
		out[i] = x[i]*t + x[n+i]*(1-t)
	}
	copy(out[fade:], x[fade:n])
	return out
}

// rotateToQuietJoin turns a seamless loop so the join sits at a quiet sample.
func rotateToQuietJoin(x []float64) []float64 {
	n := len(x)
	best := n - 1
	bestVal := math.Abs(x[n-1]) + math.Abs(x[0])
	start := n - n/10
	if start < 0 {
		start = 0
	}
	for k := start; k < n-1; k++ {
		v := math.Abs(x[k]) + math.Abs(x[k+1])
		if v < bestVal {
			bestVal = v
			best = k
		}
	}
	out := make([]float64, n)
	for i := 0; i < n; i++ {
		out[i] = x[(best+1+i)%n]
	}
	return out
}

func writeWAV(path string, x []float64) error {
	data := make([]byte, len(x)*2)
	for i, v := range x {
		s := math.Round(v * 32767)
		if s > 32767 {
			s = 32767
		}
		if s < -32768 {
			s = -32768
		}
		binary.LittleEndian.PutUint16(data[i*2:], uint16(int16(s)))
	}
	buf := make([]byte, 44+len(data))
	copy(buf[0:4], "RIFF")
	binary.LittleEndian.PutUint32(buf[4:8], uint32(36+len(data)))
	copy(buf[8:12], "WAVE")
	copy(buf[12:16], "fmt ")
	binary.LittleEndian.PutUint32(buf[16:20], 16)
	binary.LittleEndian.PutUint16(buf[20:22], 1) // PCM
	binary.LittleEndian.PutUint16(buf[22:24], 1) // mono
	binary.LittleEndian.PutUint32(buf[24:28], sampleRate)
	binary.LittleEndian.PutUint32(buf[28:32], sampleRate*2)
	binary.LittleEndian.PutUint16(buf[32:34], 2)
	binary.LittleEndian.PutUint16(buf[34:36], 16)
	copy(buf[36:40], "data")
	binary.LittleEndian.PutUint32(buf[40:44], uint32(len(data)))
	copy(buf[44:], data)
	return os.WriteFile(path, buf, 0o644)
}
