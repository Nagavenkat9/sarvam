package main

import "math"

// Raga Mohanam (S R2 G3 P D2), with Sa = C.
var mohanam = map[string]float64{
	"S": 261.63, "R": 293.66, "G": 329.63, "P": 392.00, "D": 440.00,
}

type melodyNote struct {
	Name  string
	Beats float64
}

// mohanamMelody is an original 24-beat phrase in Mohanam (6 bars of 4 beats).
var mohanamMelody = []melodyNote{
	{"P", 1.5}, {"G", 0.5}, {"R", 1}, {"S", 1},
	{"R", 1}, {"G", 1}, {"P", 1.5}, {"D", 0.5},
	{"P", 1}, {"G", 1}, {"R", 1}, {"S", 1},
	{"D", 1}, {"P", 1}, {"G", 1}, {"R", 1},
	{"S", 1}, {"R", 1}, {"G", 1}, {"P", 1},
	{"D", 1.5}, {"P", 0.5}, {"G", 1}, {"S", 1},
}

// tanpura makes a soft drone. Frequencies are rounded to whole cycles over
// loopDur, so a loop's drone repeats exactly at the loop point.
func tanpura(loopDur, totalDur float64, freqs, harm []float64, cycles []int, seed int64) []float64 {
	n := seconds(totalDur)
	x := make([]float64, n)
	r := newRng(seed)
	for fi, f := range freqs {
		fq := math.Round(f*loopDur) / loopDur
		for h, amp := range harm {
			fh := fq * float64(h+1)
			if fh > 6000 {
				continue
			}
			phase := r.Float64() * 2 * math.Pi
			cyc := cycles[(fi+h)%len(cycles)]
			lfoPhase := r.Float64() * 2 * math.Pi
			gain := amp / float64(fi+1)
			for i := 0; i < n; i++ {
				t := float64(i) / sampleRate
				lfo := 0.75 + 0.25*math.Sin(2*math.Pi*float64(cyc)*t/loopDur+lfoPhase)
				x[i] += gain * lfo * math.Sin(2*math.Pi*fh*t+phase)
			}
		}
	}
	return x
}

// addMelody adds one pass of the Mohanam phrase, starting at startSec.
func addMelody(dst []float64, startSec, beatSec, octave, decayTime, gain float64, seedBase int64) {
	t := startSec
	for i, nt := range mohanamMelody {
		f := mohanam[nt.Name] * octave
		dur := nt.Beats*beatSec + 1.2
		note := ksPluck(f, dur, seedBase+int64(i), decayTime)
		addAt(dst, note, seconds(t), gain)
		t += nt.Beats * beatSec
	}
}

// handDrum is a low, soft hand drum hit with a falling pitch.
func handDrum(f0, f1, dur float64, seed int64) []float64 {
	n := seconds(dur)
	r := newRng(seed)
	noise := lowPass(whiteNoise(r, n), 260)
	x := make([]float64, n)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := (f0-f1)*math.Exp(-t/0.06) + f1
		phase += 2 * math.Pi * f / sampleRate
		body := math.Sin(phase) * math.Exp(-t/0.13)
		skin := noise[i] * math.Exp(-t/0.025)
		x[i] = body + 0.6*skin
	}
	return x
}

// villageLoop: 60 s, soft tanpura drone with a slow veena-like melody in
// Mohanam at 72 BPM (three passes of 20 s).
func villageLoop() []float64 {
	const dur = 60.0
	const fade = 0.5
	x := make([]float64, seconds(dur+fade))
	drone := tanpura(dur, dur+fade, []float64{130.81, 196.00, 261.63},
		[]float64{1.0, 0.55, 0.35, 0.22, 0.15, 0.10, 0.07, 0.05},
		[]int{3, 5, 6, 9}, 601)
	addAt(x, drone, 0, 0.22)
	beat := 60.0 / 72.0
	for rep := 0; rep < 3; rep++ {
		addMelody(x, float64(rep)*24*beat, beat, 1.0, 1.1, 1.8, int64(610+rep*100))
	}
	return x
}

// tensionLoop: 45 s, low drone with a sparse low hand drum for the talk screen.
func tensionLoop() []float64 {
	const dur = 45.0
	const fade = 0.5
	x := make([]float64, seconds(dur+fade))
	drone := tanpura(dur, dur+fade, []float64{65.41, 98.00, 130.81},
		[]float64{1.0, 0.4, 0.2, 0.1}, []int{2, 3, 4, 5}, 602)
	addAt(x, drone, 0, 0.4)
	for k := 0; k < 15; k++ {
		gain := 0.7
		if k%4 == 0 {
			gain = 1.0
		}
		addAt(x, handDrum(95, 55, 0.5, int64(620+k)), seconds(float64(k)*3.0), gain)
	}
	return x
}

// menuTheme: 40 s, the same melody at half speed (36 BPM) and one octave
// lower, over a deeper drone.
func menuTheme() []float64 {
	const dur = 40.0
	x := make([]float64, seconds(dur))
	drone := tanpura(dur, dur, []float64{65.41, 98.00, 130.81},
		[]float64{1.0, 0.5, 0.3, 0.18, 0.1}, []int{2, 3, 4, 5}, 603)
	addAt(x, drone, 0, 0.22)
	addMelody(x, 0, dur/24.0, 0.5, 1.8, 1.9, 630)
	return x
}

// winSting: 3 s, an ascending Mohanam phrase with plucked strings and bells.
func winSting() []float64 {
	x := make([]float64, seconds(3.0))
	notes := []struct{ freq, start float64 }{
		{523.25, 0.0}, {659.25, 0.22}, {783.99, 0.44}, {880.00, 0.66}, {1046.50, 0.88},
	}
	for i, nt := range notes {
		addAt(x, ksPluck(nt.freq, 2.0, int64(700+i), 0.9), seconds(nt.start), 1.2)
		addAt(x, bellNote(nt.freq, 1.8), seconds(nt.start), 0.25)
	}
	drone := tanpura(3.0, 3.0, []float64{130.81}, []float64{1, 0.4, 0.2}, []int{1, 2}, 701)
	addAt(x, drone, 0, 0.2)
	return x
}

// loseSting: 3 s, a descending phrase, softer and lower.
func loseSting() []float64 {
	x := make([]float64, seconds(3.0))
	notes := []struct{ freq, start float64 }{
		{440.00, 0.0}, {392.00, 0.35}, {329.63, 0.70}, {293.66, 1.05}, {261.63, 1.40},
	}
	for i, nt := range notes {
		note := lowPass(ksPluck(nt.freq, 1.8, int64(710+i), 0.7), 1600)
		addAt(x, note, seconds(nt.start), 1.2)
	}
	drone := tanpura(3.0, 3.0, []float64{65.41, 98.00}, []float64{1, 0.4, 0.2}, []int{1, 2}, 711)
	addAt(x, drone, 0, 0.25)
	return x
}
