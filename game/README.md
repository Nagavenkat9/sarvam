# WHO BROKE YOU — Godot game (Person 1)

Level 2 grey-box with menu, map, settings, pause, cutscene, voice input and reply voice.
Steps 1–5, 7 and 8 of `Person 1.md`. Models (step 6) are made separately and loaded when present.

## What is in here

- **Step 1:** hero capsule walks on a grey floor with WASD; fixed angled camera follows.
- **Step 2:** press E near a clue box or a person; text appears.
- **Step 3:** talk screen with Dhanraj and Avva, patience lamps, hint, restart, grade screen.
- **Step 4:** hold **V** (or hold the **Hold to speak** button) to record; release to send.
  - The `Mic` bus (`default_bus_layout.tres`) has a Record effect and is muted.
  - Stops at 15 s; under 0.5 s shows "Hold V while you speak."
  - First use shows the voice consent once. No microphone shows a message and typing still works.
  - V only types a letter when the text box is focused and already has text.
- **Step 5:** the 3D world is drawn in a `SubViewport` at `480 × 270` (`PIXEL_SIZE` in `scripts/level.gd`),
  shown through a Nearest-filtered `TextureRect`. UI stays outside and sharp. Camera snaps to whole pixels.
- **Step 7:** `scripts/scene_play.gd` plays the cutscene list from the level file: `cam_1`–`cam_4`,
  black bars, subtitles, slow camera push, Esc to skip. Missing figures/anims use a grey capsule.
- **Step 8:**
  - `scenes/menu.tscn`: title, Play, Language (తెలుగు / हिन्दी / English), Settings, Quit.
    Calls `/health` in the background and shows a small status dot; never blocks the menu.
  - `scenes/map.tscn`: 6 lit places from PRD section 6 plus 42 faint spots under mist.
    Hover shows name, mode and best grade. Only Level 2 can be played; the other five say Coming soon.
  - Settings: volume, fullscreen, server address (used by `api.gd`, default `http://localhost:8080`),
    Judge mode (unlocks every level that exists). Language, settings and best grades save to
    `user://save.cfg` with `ConfigFile`.
  - Grade screen has **Back to map**. Esc while exploring opens the pause menu (Resume, Restart level, Back to map).
  - Fonts: Noto Sans with Noto Sans Telugu and Noto Sans Devanagari fallbacks (`fonts/`, see `CREDITS.md`).
- **Level file:** `content/level_02.json` is read if present; otherwise `scripts/level.gd` placeholder data is used.
  Empty languages fall back to English.
- **Reply voice:** when `voice_id` is not empty, the text shows first, then `GET /voice/{id}` is fetched
  through `api.gd` and played. A 404 or failure is silent. Sound stops when the talk screen closes.
- **Models:** if `res://models/NAME.glb` exists it replaces the grey box; otherwise the grey box stays.
  - People: `NAME` is the NPC `model` field (`merchant`, `old_woman`, ...). Clues use the clue `model` field or clue id.
  - Scenery: `house_tile_a`, `house_tile_b`, `grain_store` (child node `door` slides up),
    `bridge_broken`, `bridge_fixed`, `cart_bullock`, `banyan`, `stepwell`, `porch_avva`, `palm`, `banana`.
  - Cutscene figures use `res://models/<who>.glb` when present, else the grey capsule.
  - Models are 1 unit = 1 metre, origin at the base centre, facing +Z. Collisions stay simple boxes.

## Run

1. Start a server on `http://localhost:8080` (or set another address in Settings).
   - Person 2's server in fake mode: `FAKE=1 go run .` inside `server/`.
   - Or, to test without it: `python game/tools/mock_server.py` (stand-in only, never shipped).
2. Open `game/project.godot` in Godot 4.4 or newer and press **F5**.
   - Or from a terminal: `godot --path game`

Before a build, run `game/tools/sync.bat` to copy `content/` into `game/content/` and `voices/` into `game/audio/voices/`.

## Controls

| Key | Action |
|---|---|
| W A S D | Walk |
| E | Read a clue / talk to a person |
| Hold V | Speak (release to send) |
| Hold "Hold to speak" | Speak with the mouse |
| Enter | Send typed text |
| Tab | Clue notebook |
| Esc | Skip cutscene / leave a conversation / close notebook / pause while exploring |

## Level 2 markers (`scenes/places/village.tscn`)

`spawn_hero`, `npc_dhanraj`, `npc_avva`, `clue_carts`, `clue_bridge`, `clue_ledger`, `cam_1`, `cam_2`, `cam_3`, `cam_4`

If one is missing, the game prints `Level 2: marker missing: <name>` and carries on.

## Test

With `python game/tools/mock_server.py` running on port 8080:

```
godot --headless --path game res://tools/test_flow.tscn
godot --path game res://tools/font_test.tscn
```

`font_test.tscn` shows English, Telugu and Hindi text with joined letters (see `tools/font_check.png`).
The mock server also answers `GET /voice/<id>` with a short beep WAV and accepts a WAV in `wav_b64`.

## Server

Only `scripts/api.gd` talks to the server. The address comes from Settings (`Game.server_url`),
default `http://localhost:8080`.
