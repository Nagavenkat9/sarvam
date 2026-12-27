# WHO BROKE YOU — Godot game (Person 1)

Grey-box Level 2. Steps 1–3 of `Person 1.md` only.

## What is in here

- **Step 1:** hero capsule walks on a grey floor with WASD; fixed angled camera follows.
- **Step 2:** press E near a clue box or a person; text appears.
- **Step 3:** typed talk screen with Dhanraj and Avva, patience lamps, hint, restart, grade screen.

Not built yet: microphone (step 4), pixel filter (step 5), models (step 6), cutscene (step 7), map and menu (step 8).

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
| Enter | Send typed text |
| Tab | Clue notebook |
| Esc | Leave a conversation / close the notebook |

## Level 2 markers (`scenes/places/village.tscn`)

`spawn_hero`, `npc_dhanraj`, `npc_avva`, `clue_carts`, `clue_bridge`, `clue_ledger`, `cam_1`, `cam_2`, `cam_3`, `cam_4`

If one is missing, the game prints `Level 2: marker missing: <name>` and carries on.

## Server

Only `scripts/api.gd` talks to the server. The address is `const BASE` at the top of that file.
