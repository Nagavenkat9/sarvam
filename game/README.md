# WHO BROKE YOU — Godot game (Person 1)

A voice-driven 3D game about power, set in the kingdom of Veerapuram.
Levels 1, 2 and 3 are playable; Levels 4–6 show as Coming soon on the map.

## What is in here

- **Main menu** (`scenes/menu.tscn`): title, Play, Language (తెలుగు / हिन्दी / English), Settings, Quit.
  Calls `/health` in the background and shows a small status dot; never blocks the menu.
- **Level map** (`scenes/map.tscn`): 6 lit places from the design and 42 faint spots under mist.
  Hover shows name, mode and best grade. Levels 1, 2 and 3 are playable; 4–6 say Coming soon.
  Unlock rules: Easy (1, 2) always open; Medium (3, 4) need both easy levels; Hard (5, 6) need both
  medium levels with B or better. Judge mode opens every level that exists.
- **Settings**: volume, fullscreen, pixel look, server address (used by `api.gd`, default
  `http://localhost:8080`), Judge mode. Language, settings and best grades save to `user://save.cfg`
  with `ConfigFile`.
- **Pixel look**: Strong 480×270, Light 960×540 (default), Off (full window size). The 3D world is drawn
  in a `SubViewport` and shown through a `TextureRect`; UI stays outside and sharp. The camera snaps to
  whole pixels so walking does not shimmer.
- **Levels** (`scripts/level.gd` loads any level by number from `content/level_XX.json`):
  - Level 1 — `scenes/places/office.tscn`: records office yard, desk, map table, scroll shelves, trench.
    Winning the flip makes the men climb out of the trench.
  - Level 2 — `scenes/places/village.tscn`: grain store, houses, stepwell, banyan, Avva's porch, river,
    bridge and carts. Winning opens the store, mends the bridge and moves a cart across.
  - Level 3 — `scenes/places/gate.tscn`: canal gate, clay bank, pot and record keeper seat.
    After finding clay and pot, press E at the flat stone to place the clay gate, press E again to pour
    water; the model breaks and `/puzzle` is called with `clay_gate`. Winning the flip stops the work.
- **Cutscenes** (`scripts/scene_play.gd`): plays the cutscene list from the level file using `cam_1`–`cam_4`,
  black bars, subtitles, a slow camera push and Esc to skip. Missing figures or animations fall back to a
  coloured capsule with code-made tilt or bend.
- **Talk screen**: live pixelated close-up of the character model in a small `SubViewport`, changing with
  mood; patience lamps; hint; typed text or voice.
- **Voice input** (`scripts/mic.gd`): hold **V** (or hold the **Hold to speak** button) to record; release
  to send. The `Mic` bus has a Record effect and is muted. Stops at 15 s; under 0.5 s shows
  "Hold V while you speak." First use shows the voice consent once. No microphone shows a message and
  typing still works. V only types a letter when the text box is focused and already has text.
- **Reply voice**: when `voice_id` is not empty, the text shows first, then `GET /voice/{id}` is fetched
  through `api.gd` and played. A 404 or failure is silent. Sound stops when the talk screen closes.
- **World**: warm sandy earth with blended earth colours, lighter paths with cart tracks, muddy river
  edges, a shining river with ripples, dense grass (MultiMesh), flowers, rocks, reeds, palms, bananas,
  story props (cot, firewood, hens, goat, resting bullock, clothes line, grain basket, diya lamps,
  well pulley, signpost, pots, haystack, market stall, boats), fences, fields and trees beyond the edge,
  dust, cooking smoke, birds, swaying plants and pecking hens. Decoration never covers paths, markers,
  clues or people.
- **Models**: `res://models/NAME.glb` is used when present, else a neat coloured fallback shape.
  People use the NPC `model` field; clues use the clue `model` field or clue id; scenery uses
  `house_tile_a`, `house_tile_b`, `grain_store` (child `door` slides up), `bridge_broken`, `bridge_fixed`,
  `cart_bullock`, `banyan`, `stepwell`, `porch_avva`, `palm`, `banana`, `office`, `trench`, `canal_gate`,
  `clay_gate`, `clay_gate_broken`, and the story prop names. Collisions stay simple boxes.
- **Fonts**: Noto Sans with Noto Sans Telugu and Noto Sans Devanagari fallbacks (`fonts/`, see `CREDITS.md`).

## Run

1. Start a server on `http://localhost:8080` (or set another address in Settings).
   - Person 2's server in fake mode: `FAKE=1 go run .` inside `server/`.
   - Or, for the mock stand-in: `python game/tools/mock_server.py` (never shipped).
2. Open `game/project.godot` in Godot 4.4 or newer and press **F5**.
   - Or from a terminal: `godot --path game`

Before a build, run `game/tools/sync.bat` to copy `content/` into `game/content/` and `voices/` into
`game/audio/voices/`.

## Controls

| Key | Action |
|---|---|
| W A S D | Walk |
| E | Read a clue / talk to a person / use the flat stone |
| Hold V | Speak (release to send) |
| Hold "Hold to speak" | Speak with the mouse |
| Enter | Send typed text |
| Tab | Clue notebook |
| Esc | Skip cutscene / leave a conversation / close notebook / pause while exploring |

## Markers

- Level 1 (`scenes/places/office.tscn`): `spawn_hero`, `npc_somayya`, `npc_foreman`, `clue_slope`,
  `clue_old_map`, `clue_seal`, `cam_1`–`cam_4`.
- Level 2 (`scenes/places/village.tscn`): `spawn_hero`, `npc_dhanraj`, `npc_avva`, `clue_carts`,
  `clue_bridge`, `clue_ledger`, `cam_1`–`cam_4`.
- Level 3 (`scenes/places/gate.tscn`): `spawn_hero`, `npc_karim`, `npc_tatayya`, `clue_crack`, `clue_clay`,
  `clue_pot`, `puzzle_stone`, `cam_1`–`cam_4`.

If one is missing, the game prints `Level N: marker missing: <name>` and carries on.

## Test

With `python game/tools/mock_server.py` running on port 8080 (or set `TEST_SERVER` and `MOCK_PORT`):

```
godot --headless --path game res://tools/test_flow.tscn
```

With the Go server in fake mode on port 8095 (`FAKE=1 PORT=8095 go run .` inside `server/`):

```
godot --headless --path game res://tools/test_levels.tscn
```

Screenshots (real window, 1280×720) are taken with `godot --path game res://tools/shots.tscn` and saved in
`tools/shots/`. `tools/font_test.tscn` shows English, Telugu and Hindi text with joined letters.

## Server

Only `scripts/api.gd` talks to the server. The address comes from Settings (`Game.server_url`),
default `http://localhost:8080`.
