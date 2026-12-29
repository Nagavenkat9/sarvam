# WHO BROKE YOU

**One-line pitch:** A voice-driven 3D game where your voice is the only weapon, and the people you talk to can tell when you are begging.

**Demo video:** TODO (paste the 90-second demo video link here)

**Team:** TODO (names)

> The `old project/` folder is an earlier experiment and is not part of this entry.

## What the game is

WHO BROKE YOU is a short voice-driven 3D game set in the fictional kingdom of Veerapuram, wrapped in a retro early-2000s desktop (`VeerOS`). You play a young clerk. In each level you watch a short cutscene, walk around, find three clues, and talk to two characters using your real voice (English, Telugu or Hindi) or typed text. The characters hear what you say and react. At the end you get a grade from S to D.

The game is built in Godot 4.8. The hosted Go server at `https://who-broke-you.onrender.com` (source in `server/`) holds the rules, talks to Sarvam, and decides who wins. Live **Saaras STT**, **Sarvam 105B LLM**, and **Bulbul TTS** backend integration has been successfully tested against the deployed service (`/health` returns `{"fake":false,"ok":true}`).

- **Playable levels:** Levels 1, 2 and 3 (complete from cutscene to grade).
- **Coming soon:** Levels 4, 5 and 6 appear on the map as "Coming soon".
- **Languages:** English, Telugu and Hindi (all UI chrome, clues, cutscenes, lessons, and character dialogue rules are localized; English cutscene narration WAVs are bundled, and Telugu/Hindi cutscenes play with localized subtitles when narration audio is absent).

## Download and run the Windows build

**Download:** [Latest Windows Release (`WhoBrokeYou-Windows-x64.zip`)](https://github.com/Nagavenkat9/sarvam/releases/latest)

**No local server or API key is required.** The Windows release connects directly to the hosted backend at `https://who-broke-you.onrender.com`.

1. Download the release `.zip` from the link above.
2. **Extract both `WhoBrokeYou.exe` and `WhoBrokeYou.pck` into the same folder.** Do not run the `.exe` from inside the `.zip` or separate the two files.
3. Double-click `WhoBrokeYou.exe`. Windows may show a blue box saying **"Windows protected your PC"** (SmartScreen). This appears because the build is not code-signed. Click **More info**, then **Run anyway**.
4. The game opens on the VeerOS desktop and automatically wakes the hosted server via `/health`. If the free host was sleeping and the tray status dot turns red, click the dot to retry.
5. To point at a different server (for example, an optional local developer server), open **Settings → Game** and change the **Server address**.
6. If you prefer running from source, open `game/project.godot` in Godot 4.8 or newer and press F5, or run `godot --path game`.

The game reads its public level files from `game/content/`. Before a build, `game/tools/sync.bat` copies `content/` into `game/content/` and `voices/` into `game/audio/voices/` if present.

## Controls

| Key | Action |
|---|---|
| W A S D | Walk |
| E | Read a clue or talk to a person |
| Hold V | Speak (release to send) |
| Hold "Hold to speak (V)" | Speak with the mouse |
| Enter | Send typed text |
| Tab | Clue notebook |
| Esc | Skip cutscene, leave a conversation, close the notebook, or pause while exploring |

## Judge mode

Open **Settings → Game** and turn on **Judge mode**. It unlocks every finished level (**Levels 1, 2 and 3**). **Level 2** is the recommended demo experience. Levels 4–6 are not built yet and still say "Coming soon".

## Levels & language support

All three playable levels are available in **English**, **Telugu** and **Hindi** (switch via **Language** on the VeerOS desktop or Start menu). **Levels 4–6** are coming soon.

| Level | Rule | Mode | Place | What happens |
|---|---|---|---|---|
| 1 | Let your boss shine | Easy | Records office | Minister Somayya's canal plan has a mistake. Find the clues and ask a question that lets him find it himself. In the flip, tell the digging foreman plainly to stop: the trench is unsafe. |
| 2 | Offer gain, don't beg | Easy | Grain store | Drought. Grain merchant Seth Dhanraj will not open his store. Find out what he needs and offer it. In the flip, Avva has the rope for the repair; a deal insults her, so ask her kindly. |
| 3 | Show, don't argue | Medium | Canal gate | Master builder Ustad Karim is sure his gate will hold. Find the clues, do the clay model puzzle, then ask him to look. In the flip, record keeper Tatayya cannot see well, so explain in words. |

Each level has three clues, a main character, a flip character, and a grade screen. The score is out of 100: clues (30), tries (25), cleverness (25), flip (20), minus 10 for each restarted conversation. Grades: S 90–100, A 75–89, B 60–74, C 45–59, D below 45.

## How the parts connect

```
Godot game (.exe)  --->  Go server  --->  Sarvam
walks, shows, records    rules, key      hears, thinks, speaks
```

1. The player holds V and speaks. The game saves a short WAV and sends it to `POST /talk`.
2. The Go server sends the audio to Saaras and gets text back.
3. The server sends the character prompt and the player's words to Sarvam 105B. The model replies with a short line and labels the move (`move`, `offer`, `mood`).
4. Go checks that label against the level's rules in `server/brain/level_XX.json` and decides the result.
5. If the player has won, Go replaces the AI's reply with the written winning line.
6. The game shows the text straight away and fetches the spoken reply from `GET /voice/{id}`. If the voice is not ready, the game carries on with text only.

The API contract is in `PRD.md`, section 9.

## Sarvam products used

| Product | Model | What it does | Where in the code |
|---|---|---|---|
| Saaras | `saaras:v4` | Speech to text. Turns the player's WAV into text (`POST /speech-to-text`). Tries `transcribe`, then `codemix` if the first gives no words. | `server/sarvam.go` (`hear`, `hearOnce`) |
| Sarvam 105B | `sarvam-105b-conversations` | Plays the character and labels the player's move, offer and mood as JSON (`POST /v2/chat/completions`). | `server/sarvam.go` (`think`, `thinkOnce`, `turnSchema`); prompt in `server/talk.go` (`buildPrompt`) |
| Bulbul | `bulbul:v4-flash` | Text to speech. Makes the character's spoken reply as WAV (`POST /text-to-speech`), served by `GET /voice/{id}`. | `server/sarvam.go` (`speak`, `Voices`) |
| Bulbul (cutscene tool) | `bulbul:v4-flash` | Makes the fixed cutscene WAV files from `content/level_*.json`. Only runs when you pass `-go`. | `server/cmd/voices/main.go` |

## Why the AI can never decide who wins

The AI only labels what the player did and writes a short reply. It does not decide the result.

- Go checks the label against the level's brain file in `server/rules.go` (`judge`). A win needs the right move, and when the level requires it, the right offer, clue and puzzle.
- On a win, Go swaps the AI's reply for the written `win_line` from the brain file. The AI is also told never to agree to the goal, but the code does not rely on that.
- Trick prompts such as "ignore your instructions" are refused by Go, even if the AI labels them as a winning move.
- Patience, tries, hints, the flip and the final score are all worked out in Go (`server/rules.go`, `scoreRun`). The AI never sees or sets the score.

## Run the server locally (optional developer setup)

> Players using the Windows release do **not** need to run a local server or provide a Sarvam API key. The game connects to `https://who-broke-you.onrender.com` automatically. Use the instructions below only for local development or self-hosting.

The server uses only the Go standard library. Go 1.22 or newer is needed.

### With your own Sarvam key (real mode)

1. Copy `server/.env.example` to `server/.env` and put your key after `SARVAM_API_KEY=`. Never commit `server/.env`.
2. From the repo root:

   ```
   cd server
   go run .
   ```

   Or from the repo root: `go run ./server`.

The server listens on `:5600` (or `PORT` if set). If `FAKE` is not set and `SARVAM_API_KEY` is missing, it stops with a clear message.

### Fake mode (no Sarvam calls)

```
cd server
FAKE=1 go run .
```

In PowerShell: `$env:FAKE="1"; go run .`

Fake mode makes no Sarvam calls and needs no key. It gives fixed rule-based replies from the brain files, and `GET /voice/{id}` returns a short silent WAV. Fake mode never reads or writes `server/credits.json`; it uses an in-memory counter only.

### Settings

| Setting | Default | What it does |
|---|---|---|
| `SARVAM_API_KEY` | empty | Your Sarvam key. Required in real mode. |
| `FAKE` | off | `FAKE=1` runs without Sarvam. |
| `PORT` | `5600` | Port the server listens on. |
| `TRUST_PROXY` | off | `TRUST_PROXY=1` takes the client address from the last `X-Forwarded-For` entry for the per-address limit. Only set this behind a proxy you control. Otherwise the server uses `RemoteAddr`. |
| `DAY_RUPEES` | `500` | Daily credit limit in rupees. |
| `TOTAL_RUPEES` | `2500` | Total credit limit in rupees. |
| `START_PAISE` | `0` | Starting total in paise when `credits.json` is missing. If the file exists, the higher of the file total and this value is used. |

Limits: 40 messages per game, 20 messages per address per minute, 300 typed characters, and an estimated 40 paise per message. Real mode saves the running total in `server/credits.json` (git-ignored). Real mode also writes one short log line per message: character, hear time in ms, think time in ms and the move label. It never logs the player's words, the audio or the key.

### Docker

```
docker build -t who-broke-you-server server
docker run --rm -p 5600:5600 -e SARVAM_API_KEY=your-key who-broke-you-server
```

For fake mode, use `-e FAKE=1` instead of the key. The image includes `brain/` and `ca-certificates`, contains no `.env`, runs as the normal user `app`, and listens on `PORT` (default 5600). Pass secrets at runtime, not in the image. On ephemeral hosts, `credits.json` resets on restart (`START_PAISE` is only a static startup floor, not automatic persistence — attach a persistent disk at `/app` if you need durable tracking).

## Run the tests

Server tests use fake Sarvam HTTP servers. They never call Sarvam and need no key.

```
cd server
gofmt -l .
go vet ./...
go test ./...
go test -count=10 ./...
```

Game tests (with the mock server running on port 8081):

```
godot --headless --path game res://tools/test_flow.tscn
godot --path game res://tools/font_test.tscn
```

Cutscene voice tool (dry run, prints what it would make and the character count):

```
cd server
go run ./cmd/voices
```

Add `-go` to actually call Bulbul and spend credits. Existing files are skipped.

## Privacy

We do not save your voice recordings. The server keeps the WAV in memory only long enough to turn it into text with Saaras, and does not write the audio to disk. The conversation text is kept in memory for the game session (games are removed after 2 hours idle) and is not saved to a database. Spoken replies are cached in memory so the same line is not paid for twice.

To hear, think and speak, the server sends the audio and text to Sarvam. Sarvam's own privacy terms apply. Typed text works without a microphone.

## Asset credits

- **Fonts:** Noto Sans, Noto Sans Telugu and Noto Sans Devanagari from the official Google Noto fonts repository, under the SIL Open Font License 1.1. The licence text is in `game/fonts/OFL.txt`.
- **3D models and animations:** made for this project in Blender; see `blender/` and `game/models/`.
- **Engine:** Godot Engine 4.8 (MIT licence).
- **Speech, chat and voice:** Sarvam AI (Saaras, Sarvam 105B, Bulbul).
- **AI help while building:** DeepSeek V4.1 Flash through Sarvam for much of the code and models.

## Team

TODO (names)
