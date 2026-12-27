# WHO BROKE YOU: Person 1, Godot and Blender (Venkat)

Read `PRD.md` first. This file is your own work list.

## You own

- Everything the player sees and touches
- The Godot project, in `game/`
- All 3D models and animation, in `blender/`
- Building the levels and cutscenes **from Person 2's scripts**
- The final `.exe`

## You do not own

- What characters say, who wins, the score, or anything from Sarvam. That is Person 2.

**The dividing line:** Person 2 writes the situation. You make it real on screen. If a line of dialogue is wrong, tell him. If a door is in the wrong place, that is yours.

---

## 1. Set up (about 1 hour)

- [ ] Godot 4.4 or newer, standard version, with Windows export templates
- [ ] Blender, any recent version
- [ ] Clone the repo and create the Godot project inside `game/`
- [ ] Turn on the microphone: Project Settings, search **Enable Input** under Audio
- [ ] Download free CC0 packs from Kenney and Quaternius: nature, village props, characters
- [ ] Keep a `CREDITS.md` and add each pack as you download it. Check each licence.

Godot's own language, GDScript, is the quickest choice here. It is short and easy to pick up, and nearly every tutorial uses it.

---

## 2. Order of work

**Do not open Blender until step 5.** Grey boxes first.

| Step | Task | Done when |
|---|---|---|
| 1 | Hero capsule walks on a grey floor | WASD works, camera follows |
| 2 | Press E near a box | Text appears |
| 3 | Talk screen, typed text only | The server's reply appears |
| 4 | Hold V to speak | `heard` shows your words |
| 5 | Pixel filter | The world is pixelated, the text is sharp |
| 6 | Village models | Level 2 looks right |
| 7 | Cutscene player | Level 2 opening plays from the JSON file |
| 8 | Grade screen and level map | You can go from map to level to grade to map |
| 9 | Levels 1 and 3 | Both can be played |
| 10 | Export the `.exe` | It runs on another laptop |

Steps 1–4 are tonight's work.

---

## 3. Godot scenes

```
game/scenes/
  main.tscn          loads everything else
  menu.tscn          play, language, settings, quit
  map.tscn           kingdom map
  level.tscn         the shared level frame
  places/
    village.tscn     Levels 1, 2 and 3
    ghat.tscn        Level 4
    fort.tscn        Level 5
    hut.tscn         Level 6
  hero.tscn
  npc.tscn           one scene for all characters, the model is swapped
  clue.tscn
  ui/
    talk.tscn  notes.tscn  grade.tscn  subs.tscn
```

`level.tscn` loads a place and a level file, then puts characters and clues at the right markers. **Build it once and reuse it.** A new level should need no new code, except the puzzle in Level 3, the word limit in Level 5 and the knocks in Level 6.

### Scripts

| File | Job |
|---|---|
| `api.gd` | The only file that talks to the server. Global (autoload). |
| `game.gd` | Language, unlocked levels, best grades. Global (autoload). |
| `hero.gd` | Walking and the E key |
| `level.gd` | Runs the 5 steps in order |
| `scene_play.gd` | Plays cutscenes from the level file |
| `mic.gd` | Records while V is held |
| `talk.gd` | Conversation screen |

### Level steps

```
CUTSCENE -> EXPLORE -> TALK_MAIN -> FLIP -> GRADE
```

- The flip character refuses to talk until the main character is won.
- The player may leave a conversation, explore more, then come back.
- When the flip is won, call `/finish` and show the grade.

---

## 4. The pixel filter

1. Put the 3D world inside a `SubViewport` of **480 × 270**.
2. Show it through a `TextureRect` that fills the screen, with the filter set to **Nearest**.
3. Keep every label and button **outside** the `SubViewport`, so Telugu and Hindi stay readable.
4. Turn off anti-aliasing inside the `SubViewport`.
5. If the picture shimmers while walking, snap the camera to whole pixels.

If it looks too rough, try 640 × 360.

**Camera:** orthographic, tilted down about 35 degrees, turned 45 degrees. It follows the hero smoothly and never rotates.

---

## 5. Recording the voice

1. Make an audio bus called `Mic` and add a **Record** effect.
2. **Mute** the bus, or players will hear themselves.
3. Play an `AudioStreamMicrophone` on that bus.
4. V pressed: start recording. V released: stop.
5. Save as WAV, read the bytes, turn them into base64, and send as `wav_b64`.

Limits:

- Stop automatically at **15 seconds**. Sarvam's direct speech request allows 30 at most.
- Under half a second: do not send. Show "Hold V while you speak".
- Record in mono if you can, to keep the upload small.

**Before the first recording, show this once:** "Your voice is sent to our server and to Sarvam to understand your words. We don't save it." Offer typing instead.

---

## 6. Talking to the server

Every address and field is in `PRD.md`, section 9.

- Keep the server address in one place, so switching from `localhost` to the live server takes one change.
- Call `/health` from the menu, so a sleeping server wakes up before the player needs it.
- Time out after 15 seconds and show "The messenger is slow today. Try again?"
- Show `reply` first, then fetch the voice.
- If the voice fails, carry on with text only. Never freeze.
- Disable V while waiting for an answer.

**Do not wait for Person 2.** His server has a fake mode that gives fixed replies without Sarvam. Use it from the first hour.

---

## 7. Screens

### Talk screen

- Character on the left, with their mood
- Name and reply at the bottom
- "You said: ..." in small text. This builds trust when speech is misheard.
- Patience shown as **oil lamps** that go out one by one
- "Hold V to speak" and a text box
- `hint`, when the server sends one

### Grade screen

- One large letter that stamps down like a royal seal
- The four score parts, filling one after another
- "Your best line", taken from `best_line`
- The lesson in one sentence
- Play again, or back to the map

### Clue notebook

A palm-leaf page with three empty lines. Each clue writes itself in.

### Level map

- A small view of the kingdom with six places lit
- 42 more spots under mist
- Hover to see the name, mode and best grade
- Locked levels show what is needed to open them

### Fonts

Noto Sans, Noto Sans Telugu and Noto Sans Devanagari. Test joined letters in Telugu and Hindi **on the first day**, not the last.

---

## 8. Blender rules

- 1 unit = 1 metre. The hero is 1.7 m tall.
- Apply rotation and scale before exporting.
- Put the origin at the base, in the centre.
- Export as `.glb` into `game/models/`.
- One small shared colour texture for everything. No detailed textures: the pixel filter hides them.
- File names: `house_tile_a.glb`, `cart_bullock.glb`

| Type | Triangle limit |
|---|---|
| Small prop | 300 |
| Character | 1,500 |
| House | 2,000 |
| Hero building | 4,000 |

Make big, simple shapes. Exaggerate roofs and doors. At 480 × 270, anything smaller than a hand disappears.

---

## 9. Models to make

**Model it yourself only if it looks Indian. Take everything else from free packs.**

### First: Level 2

| Model | Source | Name |
|---|---|---|
| Tiled house, 2 versions | Blender | `house_tile_a`, `house_tile_b` |
| Grain store with a big door that opens | Blender | `grain_store` |
| Broken bridge, and the mended one | Blender | `bridge_broken`, `bridge_fixed` |
| Bullock cart with sacks | Blender | `cart_bullock` |
| Banyan tree | Blender | `banyan` |
| Stepwell | Blender | `stepwell` |
| Avva's porch with a rope | Blender | `porch_avva` |
| Coconut palm, banana plant | Pack, or quick Blender | `palm`, `banana` |
| Bullock | Pack, recoloured | `bullock` |
| Rocks, grass, pots, sacks, fences | Pack | as they are |
| Rangoli | Flat image | `rangoli` |

### Second: Levels 1 and 3

| Model | Source | Name |
|---|---|---|
| Records office: desk, scrolls, map | Pack plus Blender | `office` |
| Trench with planks | Blender | `trench` |
| Canal gate | Blender | `canal_gate` |
| Clay model, whole and broken | Blender | `clay_gate`, `clay_gate_broken` |

### Only if there is time: Levels 4 to 6

River ghat, coracle, inn, king's hall, healer's hut.

---

## 10. Characters

Make **one body** and change the clothes, colours and hair. Person 2 uses these exact names in `model`.

| Model name | Who | Level |
|---|---|---|
| `hero` | Young clerk, shoulder bag | All |
| `farmer` | Thin, headcloth | 2 |
| `merchant` | Big turban, gold chain | 2 |
| `old_woman` | White saree, walking stick | 2 |
| `minister` | Long coat, tall cap | 1 |
| `clerk` | Same as the hero, other colours | 1 |
| `foreman` | Bare arms, headcloth | 1 |
| `builder` | Grey beard, measuring rod | 3 |
| `old_man` | Thick glasses, shawl | 3 |

Levels 4 to 6 need `innkeeper`, `guard`, `messenger`, `king`, `stable_boy`, `lamp_man` and `mother`. Recolour existing ones.

### Animations

Person 2 uses these exact names in `anim`:

`idle`, `walk`, `talk`, `kneel`, `angry`, `happy`, `sad`, `point`, `turn_away`, `give`

A free library such as Mixamo can rig the body and supply most of these. Set a limit of **2 hours** on characters. If rigging fights you, use a ready-made rigged character pack and recolour it.

---

## 11. Markers

Place empty `Marker3D` nodes with the exact names from the level file. For Level 2:

```
spawn_hero
npc_dhanraj     npc_avva
clue_carts      clue_bridge     clue_ledger
cam_1   cam_2   cam_3   cam_4
```

If a marker is missing, print a clear message naming it. Do not crash.

### Level 2 layout

```
          [banyan]        [Avva's porch]

  [house]        [stepwell]        [house]

        [GRAIN STORE]  Dhanraj, ledger

  spawn --->   path   --->   river
                            [broken bridge]
                            [3 carts]
```

It should take about 15 seconds to walk from one end to the other. Smaller is better.

---

## 12. Cutscenes

Play them **inside Godot**. Do not render them in Blender.

For each step in the `cutscene` list:

1. Cut to the camera in `cam`
2. Play `anim` on `who`
3. Play the voice file from `audio/voices/`, using the name in `voice` and the language, such as `l2_c1_te.wav`
4. Show the subtitle
5. Wait for the voice to finish, or for `sec` seconds, whichever is longer

Always allow Esc to skip. Add black bars at the top and bottom, and a slow camera push. That alone makes it feel like a film.

---

## 13. Special parts

| Level | Extra work |
|---|---|
| 2 | When won: the store door opens. After the flip: swap the bridge, and one cart crosses. |
| 3 | Pick up the clay, place it, pour the water, the model breaks. Then call `/puzzle` with `clay_gate`. |
| 5 | Big word counter from `words_left` |
| 6 | Close the door and call `/puzzle` with `hut_closed`. Three knocks. "Stay silent" sends `silent: true`. |

---

## 14. Sound

- Footsteps on dirt, door creak, water, birds, crickets for hard levels
- A stamp sound for the grade
- One calm loop with veena or flute, CC0 or clearly licensed
- Lower the music while anyone is speaking

---

## 15. Building the `.exe`

- [ ] Copy `/content` into `game/content` and `/voices` into `game/audio/voices`
- [ ] Set the live server address
- [ ] Export for Windows, release build
- [ ] Check that no key or `server/brain` file is inside
- [ ] Zip it and send it to someone who doesn't have Godot
- [ ] Test it without a microphone, and with the internet off
- [ ] Attach it to a GitHub Release

**Make a test build on 28 December.** Do not discover export problems on the last evening.

---

## 16. What you need from Person 2, and when

| What | When |
|---|---|
| Server in fake mode | 27 Dec, 6 pm |
| `content/level_02.json`, English | 27 Dec, 8 pm |
| Level 2 cutscene voices | 28 Dec, 1 pm |
| Level 1 and 3 files | 28 Dec, 6 pm |
| Live server address | 29 Dec, 1 pm |

## What you owe him

| What | When |
|---|---|
| Grey-box Level 2 he can play | 27 Dec, 11 pm |
| A list of any new marker, model or animation names | Whenever they change |
| Clean screen recordings for the video | 29 Dec, 4 pm |

---

## 17. Your checklist

- [ ] The hero never gets stuck on scenery
- [ ] Every clue is visible from the path
- [ ] The E prompt always shows what it does
- [ ] Telugu and Hindi text is never cut off
- [ ] No screen is a dead end
- [ ] The game holds 60 fps on your weaker laptop
- [ ] Level 2 can be finished three times in a row without a bug
