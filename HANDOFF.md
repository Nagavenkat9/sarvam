# WHO BROKE YOU: finish the project

Venkat has handed the remaining work to you. The game is playable. What is left is polish, languages, the Windows build, hosting, the video and the submission.

**Our deadline: 29 December, 8 pm IST.** The official deadline is not confirmed. Ask on the Sarvam Discord first.

---

## Part 1: What you do by hand (15 minutes)

1. Make sure you can push to `https://github.com/Nagavenkat9/sarvam`. If not, ask Venkat to add you under Settings, Collaborators.
2. Install Git, Go and Godot 4.8 (the standard version, not .NET).
3. Clone the repo and copy `server/.env.example` to `server/.env`.
4. Put a Sarvam key in `server/.env` as `SARVAM_API_KEY=`. Use your own, or get Venkat's privately. **Never put it in GitHub, a chat with an AI, or a screenshot.**
5. Run the game:
   - In `server/`, run `go run .` It listens on port 5600.
   - Open `game/project.godot` in Godot and press F5.
   - `play.bat` does both, but it looks for Godot in Venkat's folder layout. Change the `GODOT` line at the top for your laptop. It has not been tested yet.
6. Ask on Discord: the exact deadline, and whether an `.exe` plus a video is accepted.
7. Open your AI coding tool in the repo folder and paste everything in Part 2.

Only a person can do these: play with a real voice, check the Telugu and Hindi, record the video, make hosting accounts, and submit.

---

## Part 2: Prompt for your AI coding tool

Copy from here to the end of the file.

---

You are finishing WHO BROKE YOU, a voice-driven 3D Windows game for the Sarvam Year-End Hackathon, track Open Initiative. Work in this repo. I am a beginner, so explain choices in simple words.

**Our deadline is 29 December, 8 pm IST.** A smaller finished game beats a bigger broken one.

### Read first

`PRD.md`, `README.md` and `game/README.md`. Ignore `old project/`; it is not part of the entry. Where `PRD.md` and this prompt disagree, follow this prompt.

### How it works

- The player is a clerk in the made-up kingdom of Veerapuram. Each level: cutscene, find 3 clues, talk to a main character by voice, then a second character who needs the opposite approach, then a grade.
- Godot game (`game/`) → Go server (`server/`, port 5600) → Sarvam. Saaras hears, Sarvam 105B plays the character and labels the player's move, Bulbul speaks.
- **The Go code alone decides who wins.** The AI never decides. Keep it that way.
- Public level text is in `content/`. Winning rules and secrets are in `server/brain/` and must never be sent to the game.
- The whole UI pretends to be an early-2000s computer called VeerOS. The UI kit is `game/ui/xp_kit.gd` and all its text is in `game/ui/xp_strings.gd`.

### What is done

- Levels 1, 2 and 3 play from start to grade. Levels 4 to 6 say "Coming soon". **Do not build them.**
- 3D village, people, sound effects and music.
- New VeerOS look: boot screen, desktop, Start menu, level folder, walking taskbar, clue pop-up, chat window, error boxes.
- 15 English cutscene voices in `voices/`.
- Server limits on messages and spending, with tests.

### Rules you must follow

1. **Secrets:** never open, print, copy or commit `server/.env`. Never ask me to paste a key.
2. **Money:** real Sarvam messages cost about ₹0.40 each. Ask me before anything that spends credits, including `go run ./cmd/voices -go`. Tests must use fake mode only.
3. **Before every push:** run the tests, look at `git status`, and check that no key, `.env`, `.exe` or `credits.json` is included. Small commits. Pull first. Never force push.
4. **Ask me before** downloading large files, making accounts, or publishing a release.
5. **Content:** everything is fictional. No real parties, castes, living people or religious figures. Do not mention or copy any book about power, its law names or its text.
6. **UI:** all icons, sounds and pictures are our own. Never use the words Windows or Microsoft inside the game, or their logo, wallpaper, icons or sounds.
7. Do not change the 3D models, the server contract or the winning rules unless something is broken.
8. If a test fails, tell me. Do not hide it or weaken the test.

### Work list, in this order

Finish and commit each one before starting the next.

**1. Check that it runs.** Run the tests below. Play Level 2 in fake mode from boot to grade. Fix anything that blocks it.

**2. Windows build (do this early, because it can fail).** Godot 4.8 Windows export templates are needed; tell me the download size first. Run `game/tools/sync.bat`, create `game/export_presets.cfg`, and export an `.exe`. Check that JSON files, fonts, voices and pictures are inside it. Some pictures are loaded straight from disk (look for `Image.load_from_file` in `menu.gd` and similar code); that usually breaks in an exported game, so load them as normal resources. Test the `.exe` from a different folder.

**3. Cutscene voices.** The player in `scene_play.gd` already looks in `game/audio/voices/`; `sync.bat` copies the files there. A shot must last until its voice ends plus 0.4 seconds, because `l1_c5` and `l3_c5` are longer than their 4-second shots. With no voice in the chosen language, play silently with subtitles. Lower the music while a voice plays.

**4. Finish the VeerOS look.** These screens still have the old style. Rebuild them from `xp_kit.gd` without changing what they do:
- Grade (`grade.gd`): a "Result" window with tabs Score and Lesson, green block bars that fill one by one, and the grade as a big stamped seal.
- Cutscene (`scene_play.gd`): a silver-blue media player window with a progress bar, a skip button, and the subtitle under the picture.
- Settings (`settings.gd`): a Control Panel window with tabs, fully translated.
- Clue notes (`notes.gd`): a Notepad-style window.
- Pause (`pause.gd`): the same style as the Start menu.

Take real screenshots at 1280x720, look at them closely, and fix cut-off text, bad alignment and empty areas.

**5. Telugu and Hindi story text.** The menus are translated, but most `te` and `hi` fields in `content/` and `server/brain/` are empty. Write natural spoken Telugu and Hindi, not word-for-word translation. Show me each level as a table (English, Telugu, Hindi) and **wait for my approval** before saving. Then run `sync.bat`. Do not make new voices without my yes. Level 2 drafts, not approved yet:

| English | Telugu draft |
|---|---|
| Seth, remember who carried your father's bier! | సేఠ్ గారూ, మీ నాన్నగారి పాడె మోసింది ఎవరో గుర్తుందా! |
| I remember. I paid you for it. | గుర్తుంది. దానికి డబ్బు ఇచ్చాను కదా. |
| My children haven't eaten since yesterday. | నా పిల్లలు నిన్నటి నుంచి ఏమీ తినలేదు. |
| Then you should have sown earlier. | అయితే ముందే విత్తనాలు వేయాల్సింది. |
| He heard every word. None of it was about him. | ఆయన ప్రతి మాటా విన్నాడు. కానీ అందులో ఆయన గురించి ఒక్క మాటా లేదు. |
| By tomorrow evening? Then bring your sacks. | రేపు సాయంత్రానికల్లానా? అయితే మీ బస్తాలు తెచ్చుకోండి. |
| Am I a shopkeeper? Keep your deals. | నేనేమైనా దుకాణం పెట్టానా? |
| Take it, child. And eat something before you go. | తీసుకో నాయనా. వెళ్ళే ముందు ఏమైనా తిని వెళ్ళు. |

**6. Host the server** so judges can play without a key. There is a `server/Dockerfile`, but nobody has test-built it yet. Suggest one simple host and guide me; I will make the account and enter the key there myself. The host's own `PORT` setting must work. Keep the spending limits on. Ask me what `START_PAISE`, `DAY_RUPEES` and `TOTAL_RUPEES` should be. Then make the hosted address the default in the exported game.

**7. README and release.** Fill every `TODO`: team names, video link, download link. Add which Sarvam product is used in which file. After my yes, publish the `.exe` as a GitHub Release.

**8. Video and submission.** Turn the 90-second plan in `PRD.md` section 16 into a shot list with exact clicks and lines. I will record it. Then give me a submission checklist and a short project description.

**If time runs short, drop things in this order:** Hindi, then the Clue notes and Pause restyle, then Settings. Never drop the build, the hosted server, the video or the submission.

### Tests

```
cd server
gofmt -l .
go vet ./...
go test ./...
```

Game flow test. Start `python game/tools/mock_server.py` first (port 8081):

```
godot --headless --path game res://tools/test_flow.tscn
```

Level test. Start the Go server first with `FAKE=1` and `PORT=8095`:

```
godot --headless --path game res://tools/test_levels.tscn
```

Both should end with `fails=0`. If you see `REFUSING TO RUN`, nothing was tested, even though it also prints `fails=0`; start the right server and try again.

### Start now

Read the files, run the tests, and tell me in a few lines what works and what does not. Then begin with item 1.
