# Sound

Every sound effect and music loop for WHO BROKE YOU is made by calculation in
`main.go`, `synth.go` and `music.go`. There are no recorded samples and no
third-party audio files. The melody is our own phrase in raga Mohanam.

- Format: 44.1 kHz, 16-bit, mono WAV.
- Fixed seeds: every run writes the same bytes.
- Levels: peaks stay under -3 dBFS, RMS is about -20 dBFS for every file.
- Loops join with no click (crossfaded, then rotated to a quiet join point).
- One-shots have short fade-ins and fade-outs.

## Run

From this folder:

```
go run .
go test ./...
```

`go run .` writes the files to `../game/audio/sfx/` and `../game/audio/music/`.
`go test ./...` checks length, peak, loudness, clipping, silence, loop joins,
fades, file size and that the WAV files match the generator.

## Sound effects (`game/audio/sfx/`)

| File | Length | Where to use it |
|---|---|---|
| `footstep_dirt_1.wav` | 0.22 s | Hero footsteps on dirt; pick one of 1–4 at random per step. |
| `footstep_dirt_2.wav` | 0.22 s | Same as above. |
| `footstep_dirt_3.wav` | 0.22 s | Same as above. |
| `footstep_dirt_4.wav` | 0.22 s | Same as above. |
| `door_creak.wav` | 0.90 s | Old wooden door opening (grain store, houses). |
| `door_slide.wav` | 0.80 s | Grain store door sliding open when Dhanraj agrees. |
| `water_loop.wav` | 12.0 s loop | Soft river near the bridge, ghat and canal gate. |
| `wind_loop.wav` | 10.0 s loop | Open-air background wind while exploring. |
| `birds_1.wav` | 0.90 s | Village daytime ambience; play at random intervals. |
| `birds_2.wav` | 0.90 s | Same as above. |
| `birds_3.wav` | 0.90 s | Same as above. |
| `hen_1.wav` | 0.70 s | Village ambience near houses. |
| `crickets_loop.wav` | 6.0 s loop | Evening or dusk ambience. |
| `lamp_out.wav` | 0.50 s | A patience lamp goes out after a bad move. |
| `good_move.wav` | 0.90 s | Soft warm bell for a good or neutral move. |
| `bad_move.wav` | 0.55 s | Low dull drum for a bad move. |
| `clue_found.wav` | 1.00 s | A clue is collected (three rising plucked notes). |
| `seal_stamp.wav` | 0.65 s | Heavy thump when the grade letter stamps down. |
| `bar_fill.wav` | 0.30 s | Score bar filling on the grade screen. |
| `button_click.wav` | 0.07 s | Pressing a menu or UI button. |
| `button_hover.wav` | 0.06 s | Hovering a menu or UI button. |
| `window_open.wav` | 0.38 s | Opening a VeerOS window (short sweep and two-note chime). |
| `error.wav` | 0.50 s | Error message box (two close bell tones beating together). |
| `balloon.wav` | 0.28 s | Yellow balloon tip appearing. |
| `startup.wav` | 2.40 s | VeerOS boot screen (ascending Mohanam chime over a soft drone). |
| `water_pour.wav` | 1.20 s | Level 3 puzzle: pouring water on the clay model. |
| `clay_break.wav` | 0.55 s | Level 3 puzzle: the clay model breaks. |
| `crowd_murmur.wav` | 5.00 s | Court or records office crowd background in cutscenes. |
| `cart_roll.wav` | 2.00 s | Bullock cart rolling across the bridge or through the village. |

## Music (`game/audio/music/`)

| File | Length | Where to use it |
|---|---|---|
| `village_loop.wav` | 60.0 s loop | Exploring the village levels: soft tanpura drone with a slow veena-like melody in Mohanam. |
| `tension_loop.wav` | 45.0 s loop | Talk screen: low drone with a sparse low hand drum. |
| `menu_theme.wav` | 40.0 s | Main menu and map: the same melody at half speed, one octave lower, over a deeper drone. |
| `win_sting.wav` | 3.0 s | Level or conversation won, and the grade screen. |
| `lose_sting.wav` | 3.0 s | Conversation lost or a low grade. |

## Notes

- Loops: `water_loop`, `wind_loop`, `crickets_loop`, `village_loop`, `tension_loop`.
- `menu_theme`, `win_sting` and `lose_sting` are one-shots with fades.
- The total size of the WAV files is about 17 MB, under the 25 MB limit.
