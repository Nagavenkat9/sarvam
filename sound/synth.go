package main

import (
	"math"
	"math/rand"
)

func seconds(s float64) int {
	return int(math.Round(s * sampleRate))
}

func newRng(seed int64) *rand.Rand {
	return rand.New(rand.NewSource(seed))
}

func whiteNoise(r *rand.Rand, n int) []float64 {
	x := make([]float64, n)
	for i := range x {
		x[i] = r.Float64()*2 - 1
	}
	return x
}

func lowPass(x []float64, fc float64) []float64 {
	y := make([]float64, len(x))
	a := 1 - math.Exp(-2*math.Pi*fc/sampleRate)
	var s float64
	for i, v := range x {
		s += a * (v - s)
		y[i] = s
	}
	return y
}

func highPass(x []float64, fc float64) []float64 {
	lp := lowPass(x, fc)
	y := make([]float64, len(x))
	for i := range x {
		y[i] = x[i] - lp[i]
	}
	return y
}

// fadeEdges applies a smooth cosine fade in and out.
func fadeEdges(x []float64, inSec, outSec float64) {
	n := len(x)
	in := int(inSec * sampleRate)
	if in > n/2 {
		in = n / 2
	}
	for i := 0; i < in; i++ {
		x[i] *= 0.5 - 0.5*math.Cos(math.Pi*float64(i)/float64(in))
	}
	out := int(outSec * sampleRate)
	if out > n/2 {
		out = n / 2
	}
	for i := 0; i < out; i++ {
		x[n-1-i] *= 0.5 - 0.5*math.Cos(math.Pi*float64(i)/float64(out))
	}
}

func addAt(dst, src []float64, start int, gain float64) {
	for i, v := range src {
		j := start + i
		if j < 0 || j >= len(dst) {
			continue
		}
		dst[j] += v * gain
	}
}

// bubble is a short rising sine blip, used in water sounds.
func bubble(freq, dur float64) []float64 {
	n := seconds(dur)
	x := make([]float64, n)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := freq * (1 + 0.6*t/dur)
		phase += 2 * math.Pi * f / sampleRate
		env := math.Sin(math.Pi*t/dur) * math.Exp(-t/(dur*0.5))
		x[i] = math.Sin(phase) * env
	}
	return x
}

// ksPluck is a Karplus-Strong plucked string, used for the veena-like notes.
func ksPluck(freq, dur float64, seed int64, decayTime float64) []float64 {
	period := int(math.Round(float64(sampleRate) / freq))
	if period < 2 {
		period = 2
	}
	r := newRng(seed)
	buf := make([]float64, period)
	prev := 0.0
	mean := 0.0
	for i := range buf {
		v := r.Float64()*2 - 1
		prev = 0.55*prev + 0.45*v
		buf[i] = prev
		mean += prev
	}
	mean /= float64(period)
	for i := range buf {
		buf[i] -= mean
	}
	// Per-sample decay so the note rings for about decayTime seconds.
	decay := math.Exp(-1.0 / (decayTime * sampleRate))
	n := seconds(dur)
	out := make([]float64, n)
	idx := 0
	for i := 0; i < n; i++ {
		cur := buf[idx]
		next := buf[(idx+1)%period]
		out[i] = cur
		buf[idx] = decay * 0.5 * (cur + next)
		idx = (idx + 1) % period
	}
	out = lowPass(out, 3600)
	fadeEdges(out, 0.002, 0.08)
	return out
}

// bellNote is a soft bell with a few decaying partials.
func bellNote(freq, dur float64) []float64 {
	n := seconds(dur)
	x := make([]float64, n)
	partials := []struct{ ratio, amp, decay float64 }{
		{1.0, 1.0, 0.45},
		{2.0, 0.35, 0.32},
		{2.76, 0.18, 0.22},
		{4.07, 0.08, 0.15},
	}
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		var v float64
		for _, p := range partials {
			v += p.amp * math.Sin(2*math.Pi*freq*p.ratio*t) * math.Exp(-t/p.decay)
		}
		x[i] = v * (1 - math.Exp(-t/0.006))
	}
	return x
}

// ---- Sound effects ----

func footstepDirt(seed int64) []float64 {
	n := seconds(0.22)
	r := newRng(seed)
	x := make([]float64, n)
	noise := lowPass(lowPass(whiteNoise(r, n), 900), 500)
	grit := highPass(whiteNoise(r, n), 1500)
	startFreq := 70 + r.Float64()*20
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		thump := math.Sin(2*math.Pi*(startFreq*t-30*t*t)) * math.Exp(-t/0.035)
		x[i] = 0.9*noise[i]*math.Exp(-t/0.045) + 0.7*thump + 0.25*grit[i]*math.Exp(-t/0.012)
	}
	return x
}

func doorCreak() []float64 {
	n := seconds(0.9)
	r := newRng(201)
	x := make([]float64, n)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := 190 + 90*math.Sin(math.Pi*t/0.9) + 25*math.Sin(2*math.Pi*3.1*t)
		phase += 2 * math.Pi * f / sampleRate
		pulse := math.Pow(0.5+0.5*math.Sin(2*math.Pi*(28+10*t)*t), 3)
		env := math.Pow(math.Sin(math.Pi*t/0.9), 0.6)
		tone := math.Sin(phase) + 0.5*math.Sin(2*phase) + 0.25*math.Sin(3*phase)
		x[i] = 0.6 * tone * pulse * env
	}
	fric := highPass(lowPass(whiteNoise(r, n), 1800), 300)
	for i := range x {
		t := float64(i) / sampleRate
		x[i] += 0.25 * fric[i] * math.Sin(math.Pi*t/0.9)
	}
	return x
}

func doorSlide() []float64 {
	n := seconds(0.8)
	r := newRng(202)
	noise := whiteNoise(r, n)
	rumble := lowPass(lowPass(noise, 220), 220)
	scrape := highPass(lowPass(noise, 1400), 350)
	x := make([]float64, n)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		env := math.Pow(math.Sin(math.Pi*t/0.8), 0.5)
		wob := 0.8 + 0.2*math.Sin(2*math.Pi*7*t)
		x[i] = (1.2*rumble[i] + 0.35*scrape[i]*wob) * env
	}
	return x
}

func waterLoop() []float64 {
	n := seconds(12.0)
	f := seconds(0.25)
	total := n + f
	r := newRng(301)
	noise := whiteNoise(r, total)
	low := lowPass(lowPass(noise, 700), 700)
	mid := highPass(lowPass(noise, 2200), 400)
	x := make([]float64, total)
	for i := 0; i < total; i++ {
		t := float64(i) / sampleRate
		swell := 0.75 + 0.15*math.Sin(2*math.Pi*3*t/12.0) + 0.10*math.Sin(2*math.Pi*5*t/12.0+1.1)
		x[i] = (low[i] + 0.35*mid[i]) * swell
	}
	for k := 0; k < 26; k++ {
		start := r.Float64() * 11.8
		freq := 350 + r.Float64()*500
		dur := 0.05 + r.Float64()*0.06
		addAt(x, bubble(freq, dur), seconds(start), 0.10+r.Float64()*0.08)
	}
	return x
}

func windLoop() []float64 {
	n := seconds(10.0)
	f := seconds(0.5)
	total := n + f
	r := newRng(302)
	noise := whiteNoise(r, total)
	x := make([]float64, total)
	var lp1, lp2 float64
	for i := 0; i < total; i++ {
		t := float64(i) / sampleRate
		cut := 450 + 180*math.Sin(2*math.Pi*2*t/10.0) + 80*math.Sin(2*math.Pi*3*t/10.0+0.7)
		a := 1 - math.Exp(-2*math.Pi*cut/sampleRate)
		lp1 += a * (noise[i] - lp1)
		lp2 += a * (lp1 - lp2)
		amp := 0.7 + 0.2*math.Sin(2*math.Pi*t/10.0+0.4) + 0.1*math.Sin(2*math.Pi*4*t/10.0)
		x[i] = lp2 * amp
	}
	return x
}

func birdCall(seed int64, chirps int, baseFreq float64) []float64 {
	n := seconds(0.9)
	r := newRng(seed)
	x := make([]float64, n)
	for k := 0; k < chirps; k++ {
		start := 0.05 + float64(k)*0.18 + r.Float64()*0.04
		dur := 0.07 + r.Float64()*0.05
		f0 := baseFreq * (0.9 + r.Float64()*0.25)
		f1 := f0 * (1.25 + r.Float64()*0.35)
		m := seconds(dur)
		phase := 0.0
		for i := 0; i < m; i++ {
			t := float64(i) / sampleRate
			u := t / dur
			f := f0 + (f1-f0)*u + 80*math.Sin(2*math.Pi*35*t)
			phase += 2 * math.Pi * f / sampleRate
			env := math.Sin(math.Pi * u)
			env *= env
			j := seconds(start) + i
			if j < n {
				x[j] += math.Sin(phase) * env
			}
		}
	}
	return x
}

func henCluck() []float64 {
	n := seconds(0.7)
	r := newRng(404)
	x := make([]float64, n)
	for k := 0; k < 4; k++ {
		start := 0.03 + float64(k)*0.14
		dur := 0.09 + r.Float64()*0.03
		f0 := 620 - float64(k)*45 + r.Float64()*30
		m := seconds(dur)
		phase := 0.0
		for i := 0; i < m; i++ {
			t := float64(i) / sampleRate
			u := t / dur
			f := f0 * (1.15 - 0.35*u)
			phase += 2 * math.Pi * f / sampleRate
			env := math.Sin(math.Pi*u) * math.Exp(-t/(dur*0.6))
			tone := math.Sin(phase) + 0.5*math.Sin(2*phase) + 0.3*math.Sin(3*phase)
			j := seconds(start) + i
			if j < n {
				x[j] += tone * env
			}
		}
	}
	noise := highPass(lowPass(whiteNoise(r, n), 2500), 800)
	for i := range x {
		t := float64(i) / sampleRate
		x[i] += 0.15 * noise[i] * math.Exp(-t/0.25)
	}
	return x
}

func cricketsLoop() []float64 {
	n := seconds(6.0)
	f := seconds(0.2)
	total := n + f
	x := make([]float64, total)
	type cricket struct{ freq, rate, phase, gain float64 }
	crickets := []cricket{
		{4300, 28, 0.0, 1.0},
		{4650, 33, 1.3, 0.7},
		{4050, 24, 2.1, 0.6},
	}
	for i := 0; i < total; i++ {
		t := float64(i) / sampleRate
		var v float64
		for _, c := range crickets {
			ph := math.Mod(c.rate*t+c.phase, 1.0)
			pulse := 0.0
			if ph < 0.35 {
				pulse = math.Sin(math.Pi * ph / 0.35)
			}
			swell := 0.65 + 0.35*math.Sin(2*math.Pi*2*t/6.0+c.phase)
			v += c.gain * pulse * swell * math.Sin(2*math.Pi*c.freq*t)
		}
		x[i] = v
	}
	return x
}

func lampOut() []float64 {
	n := seconds(0.5)
	r := newRng(406)
	x := make([]float64, n)
	noise := lowPass(whiteNoise(r, n), 900)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		puff := noise[i] * math.Exp(-t/0.07)
		f := 420*math.Exp(-t/0.35) + 180
		phase += 2 * math.Pi * f / sampleRate
		sigh := math.Sin(phase) * math.Exp(-t/0.16) * 0.5
		x[i] = 1.2*puff + sigh
	}
	return x
}

func goodMove() []float64 {
	n := seconds(0.9)
	x := make([]float64, n)
	partials := []struct{ freq, amp, decay float64 }{
		{523.25, 1.0, 0.35},
		{659.25, 0.45, 0.28},
		{783.99, 0.35, 0.22},
		{1046.50, 0.20, 0.16},
	}
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		var v float64
		for _, p := range partials {
			v += p.amp * math.Sin(2*math.Pi*p.freq*t) * math.Exp(-t/p.decay)
		}
		x[i] = v * (1 - math.Exp(-t/0.008))
	}
	return x
}

func badMove() []float64 {
	n := seconds(0.55)
	r := newRng(407)
	x := make([]float64, n)
	noise := lowPass(whiteNoise(r, n), 300)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := 95*math.Exp(-t/0.12) + 52
		phase += 2 * math.Pi * f / sampleRate
		body := math.Sin(phase) * math.Exp(-t/0.16)
		thud := noise[i] * math.Exp(-t/0.05)
		x[i] = body + 0.8*thud
	}
	return x
}

func clueFound() []float64 {
	n := seconds(1.0)
	x := make([]float64, n)
	freqs := []float64{392.00, 523.25, 659.25} // G4, C5, E5 in Mohanam
	for k, f := range freqs {
		note := ksPluck(f, 0.55, int64(500+k), 0.5)
		addAt(x, note, seconds(float64(k)*0.22), 1.0)
	}
	return x
}

func sealStamp() []float64 {
	n := seconds(0.65)
	r := newRng(408)
	x := make([]float64, n)
	noise := lowPass(whiteNoise(r, n), 450)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := 85*math.Exp(-t/0.07) + 42
		phase += 2 * math.Pi * f / sampleRate
		body := math.Sin(phase) * math.Exp(-t/0.14)
		thud := noise[i] * math.Exp(-t/0.035)
		click := 0.0
		if t < 0.006 {
			click = math.Sin(2*math.Pi*1800*t) * (1 - t/0.006)
		}
		x[i] = 1.2*body + thud + 0.25*click
	}
	return x
}

func barFill() []float64 {
	n := seconds(0.3)
	x := make([]float64, n)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		u := t / 0.3
		f := 440 + 220*u
		phase += 2 * math.Pi * f / sampleRate
		env := math.Sin(math.Pi*u) * math.Exp(-t/0.18)
		x[i] = (math.Sin(phase) + 0.3*math.Sin(2*phase)) * env
	}
	return x
}

func buttonClick() []float64 {
	n := seconds(0.07)
	r := newRng(409)
	x := make([]float64, n)
	noise := highPass(whiteNoise(r, n), 1200)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		blip := math.Sin(2*math.Pi*1400*t) * math.Exp(-t/0.008)
		x[i] = 0.7*blip + 0.5*noise[i]*math.Exp(-t/0.004)
	}
	return x
}

func buttonHover() []float64 {
	n := seconds(0.06)
	x := make([]float64, n)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		env := math.Sin(math.Pi * t / 0.06)
		x[i] = math.Sin(2*math.Pi*880*t) * env
	}
	return x
}

// windowOpen is a short airy upward sweep with a two-note chime, for opening a window.
func windowOpen() []float64 {
	n := seconds(0.38)
	r := newRng(420)
	x := make([]float64, n)
	noise := highPass(lowPass(whiteNoise(r, n), 3200), 600)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		u := t / 0.38
		f := 420 + 520*u*u
		phase += 2 * math.Pi * f / sampleRate
		env := math.Sin(math.Pi*u) * math.Exp(-t/0.22)
		x[i] = 0.55*math.Sin(phase)*env + 0.25*noise[i]*math.Sin(math.Pi*u)
	}
	addAt(x, bellNote(783.99, 0.22), seconds(0.06), 0.5)
	addAt(x, bellNote(1046.50, 0.24), seconds(0.14), 0.45)
	return x
}

// errorDing is two close bell tones beating together, like an old dialog alert.
func errorDing() []float64 {
	n := seconds(0.5)
	x := make([]float64, n)
	addAt(x, bellNote(880.0, 0.45), 0, 0.8)
	addAt(x, bellNote(932.33, 0.45), 0, 0.55)
	addAt(x, bellNote(440.0, 0.35), 0, 0.35)
	return x
}

// balloonPop is a soft rising bloop with a tiny click, for a balloon tip.
func balloonPop() []float64 {
	n := seconds(0.28)
	r := newRng(421)
	x := make([]float64, n)
	noise := highPass(whiteNoise(r, n), 1500)
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := 520 + 900*(t/0.28)
		phase += 2 * math.Pi * f / sampleRate
		env := math.Exp(-t/0.07) * (1 - math.Exp(-t/0.004))
		x[i] = 0.8*math.Sin(phase)*env + 0.35*noise[i]*math.Exp(-t/0.012)
	}
	return x
}

// startupChime is a warm ascending Mohanam phrase over a soft drone, for VeerOS starting.
func startupChime() []float64 {
	x := make([]float64, seconds(2.4))
	drone := tanpura(2.4, 2.4, []float64{130.81, 196.00, 261.63}, []float64{1.0, 0.45, 0.25}, []int{1, 2, 3}, 430)
	addAt(x, drone, 0, 0.35)
	notes := []struct {
		freq  float64
		start float64
	}{
		{392.00, 0.02}, {523.25, 0.16}, {659.25, 0.30}, {783.99, 0.44}, {1046.50, 0.62},
	}
	for i, nt := range notes {
		addAt(x, ksPluck(nt.freq, 1.6, int64(431+i), 0.9), seconds(nt.start), 0.9)
		addAt(x, bellNote(nt.freq, 1.4), seconds(nt.start), 0.22)
	}
	addAt(x, bellNote(523.25, 1.6), seconds(0.95), 0.3)
	addAt(x, bellNote(783.99, 1.6), seconds(0.95), 0.25)
	return x
}

func waterPour() []float64 {
	n := seconds(1.2)
	r := newRng(410)
	noise := whiteNoise(r, n)
	band := highPass(lowPass(noise, 2600), 500)
	x := make([]float64, n)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		env := math.Pow(math.Sin(math.Pi*t/1.2), 0.5)
		mod := 0.65 + 0.35*math.Sin(2*math.Pi*(9+3*t)*t)
		x[i] = band[i] * env * mod
	}
	for k := 0; k < 14; k++ {
		start := 0.05 + r.Float64()*1.0
		freq := 450 + r.Float64()*600
		addAt(x, bubble(freq, 0.04+r.Float64()*0.04), seconds(start), 0.25)
	}
	return x
}

func clayBreak() []float64 {
	n := seconds(0.55)
	r := newRng(411)
	x := make([]float64, n)
	crack := highPass(whiteNoise(r, n), 900)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		x[i] += crack[i] * math.Exp(-t/0.012) * 0.9
	}
	phase := 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		f := 150*math.Exp(-t/0.05) + 70
		phase += 2 * math.Pi * f / sampleRate
		x[i] += math.Sin(phase) * math.Exp(-t/0.08) * 0.8
	}
	for k := 0; k < 8; k++ {
		start := 0.06 + r.Float64()*0.3
		dur := 0.02 + r.Float64()*0.03
		freq := 800 + r.Float64()*1200
		m := seconds(dur)
		for i := 0; i < m; i++ {
			t := float64(i) / sampleRate
			j := seconds(start) + i
			if j < n {
				x[j] += 0.25 * math.Sin(2*math.Pi*freq*t) * math.Exp(-t/(dur*0.5))
			}
		}
	}
	return x
}

func crowdMurmur() []float64 {
	n := seconds(5.0)
	r := newRng(412)
	x := make([]float64, n)
	for v := 0; v < 6; v++ {
		noise := whiteNoise(r, n)
		fc := 260 + r.Float64()*380
		voice := highPass(lowPass(lowPass(noise, fc), fc), 110)
		rate := 2.2 + r.Float64()*2.0
		phase := r.Float64() * 6.28
		gain := 0.5 + r.Float64()*0.4
		for i := 0; i < n; i++ {
			t := float64(i) / sampleRate
			env := 0.35 + 0.65*math.Pow(0.5+0.5*math.Sin(2*math.Pi*rate*t+phase), 2)
			env *= 0.6 + 0.4*math.Sin(2*math.Pi*0.17*t+phase*0.5)
			x[i] += gain * voice[i] * env
		}
	}
	return x
}

func cartRoll() []float64 {
	n := seconds(2.0)
	r := newRng(413)
	noise := whiteNoise(r, n)
	rumble := lowPass(lowPass(noise, 180), 180)
	creak := highPass(lowPass(noise, 1200), 300)
	x := make([]float64, n)
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		env := math.Pow(math.Sin(math.Pi*t/2.0), 0.4)
		wheel := 0.55 + 0.45*math.Pow(0.5+0.5*math.Sin(2*math.Pi*3.2*t), 2)
		axle := 0.5 + 0.5*math.Sin(2*math.Pi*0.7*t+0.5)
		x[i] = (1.1*rumble[i]*wheel + 0.25*creak[i]*axle) * env
	}
	return x
}
