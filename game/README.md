# WHO BROKE YOU — Godot game (Person 1)

Grey-box Level 2. Steps 1–5 and 7 of `Person 1.md` (models and menus are still to come).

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
- **Level file:** `content/level_02.json` is read if present; otherwise `scripts/level.gd` placeholder data is used.
  Empty languages fall back to English.
- **Reply voice:** when `voice_id` is not empty, the text shows first, then `GET /voice/{id}` is fetched
  through `api.gd` and played. A 404 or failure is silent. Sound stops when the talk screen closes.

Not built yet: models (step 6), map and menu (step 8).

## Run

1. Start a server on `http://localhost:8080`.
   - Person 2's server in fake mode: `FAKE=1 go run .` inside `server/`.
   - Or, to test without it: `python game/tools/mock_server.py` (stand-in only, never shipped).
2. Open `game/project.godot` in Godot 4.4 or newer and press **F5**.
   - Or from a terminal: `godot --path game`

## Controls

| Key | Action |
|---|---|
| W A S D | Walk |
| E | Read a clue / talk to a person |
| Hold V | Speak (release to send) |
| Hold "Hold to speak" | Speak with the mouse |
| Enter | Send typed text |
| Tab | Clue notebook |
| Esc | Skip cutscene / leave a conversation / close the notebook |

## Level 2 markers (`scenes/places/village.tscn`)

`spawn_hero`, `npc_dhanraj`, `npc_avva`, `clue_carts`, `clue_bridge`, `clue_ledger`, `cam_1`, `cam_2`, `cam_3`, `cam_4`

If one is missing, the game prints `Level 2: marker missing: <name>` and carries on.

## Test

With `python game/tools/mock_server.py` running on port 8080:

```
godot --headless --path game res://tools/test_flow.tscn
```

The mock server also answers `GET /voice/<id>` with a short beep WAV and accepts a WAV in `wav_b64`.

## Server

Only `scripts/api.gd` talks to the server. The address is `const BASE` at the top of that file.
