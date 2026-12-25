# **Call From Broke You (2027) — 2-Person Work Division Playbook**

Companion execution guide to "Call From Broke You (2027) — Customizable PRD". Designed so both teammates ship independently in parallel with zero merge conflicts and clear daily handoffs.

# **Section 0\. Team Roster & Role Assignment**

| Role | Teammate Name | Primary Focus | Owned Repo Folders | Active Coding Models |
| :---- | :---- | :---- | :---- | :---- |
| **Person 1 — Backend & Sarvam Engine** | Person | Rust axum server, Sarvam API pipeline, grounding validator, session state, deployment | `server/`, `samples/`, `docs/PRD.md` (API section) | Kimi k3.1 / GLM 5.3 (core Rust), DeepSeek V4.1 Flash 1214 (samples/tests) |
| **Person 2 — Frontend, Audio UX & Growth** | Person | React \+ Vite \+ Tailwind UI, browser mic/audio playback, viral PNG \+ clip export, X/LinkedIn daily posts, finale demo video | `web/`, `public/`, `marketing/` | Kimi k3.1 / GLM 5.3 (audio/state), DeepSeek V4.1 Flash 1214 (UI polish/posts) |

# **Section 1\. Zero-Conflict Repo Structure & Git Rules**

## **The Golden Boundary Rule**

Person 1 and Person 2 **NEVER edit files inside each other's owned folders**. All cross-boundary communication happens strictly via the standard JSON API contracts defined in PRD Section 5\. If an endpoint payload must change, update `docs/PRD.md` first by mutual consensus.

## **Repo Folder Boundary Tree**

* `root/`: Co-owned orchestration files (`PRD.md`, `WORK_DIVISION.md`, `README.md`). Updates require a fast peer review PR.  
* `server/`: **Person 1 ONLY**. Contains `Cargo.toml`, `src/main.rs`, `src/routes.rs`, `src/sarvam.rs`, `src/grounding.rs`, `src/samples.rs`, and `Dockerfile`.  
* `web/`: **Person 2 ONLY**. Contains `package.json`, `src/mocks/apiMock.ts`, `src/screens/SetupScreen.tsx`, `src/screens/CallScreen.tsx`, `src/screens/AutopsyScreen.tsx`, and `src/components/*`.  
* `marketing/`: **Person 2 ONLY**. Contains daily build-in-public drafts (Day 1–5), the 45-second demo script, screenshots, and audio snippets.

## **Git Branching & Submission Rules**

* **Person 1 Workflow:** Branch off `main` as `feat/p1-backend` (or atomic sub-branches). Merge into `main` only when `cargo check` passes with 0 warnings/errors.  
* **Person 2 Workflow:** Branch off `main` as `feat/p2-frontend`. Merge into `main` only when `npm run build` succeeds locally.  
* **Streak Protection:** Both teammates must land at least one valid, substantial commit on `main` every single day (Dec 25–29) to guarantee the 5-day hackathon GitHub streak bonus.  
* **Mock-First Parallel Rule:** Person 2 must develop all three UI screens entirely against `web/src/mocks/apiMock.ts` on Days 1 and 2\. This mock layer strictly mirrors PRD Section 5 schemas so frontend execution is never delayed by backend development.

# **Section 2\. High-Level Ownership Matrix**

| Workstream / Feature | Person 1 (Backend) | Person 2 (Frontend & Growth) | Integration Point |
| :---- | :---- | :---- | :---- |
| **F01 Sample Statements** | Serve `/api/samples` returning 2 pre-baked realistic Indian datasets | Build 1-click sample selector cards & parsed transaction list preview | `GET /api/samples` |
| **F02 Statement Upload & Refusal** | Sarvam Vision Document parsing \+ strict INR grounding \+ 422 refusal logic | Drag-and-drop file uploader \+ visible 422 refusal alert banner | `POST /api/parse-statement` |
| **F03 Voice Clone & Personas** | Instant Voice Cloning integration \+ Bulbul v4 Flash fallback \+ consent guard | Self-consent confirmation \+ 10s audio recorder UI \+ persona selector | `POST /api/clone-voice` |
| **F04 Live Call Loop** | Orchestrate Saaras v4 (`codemix`) \-\> 105B \-\> TTS audio with strict grounding | Incoming ring screen, active waveform, flashing txn card, hold-to-talk mic | `POST /api/call/start` & `/turn` |
| **F05 Prism Excuse-O-Meter** | Compute Sarvam Prism score \+ enforce 2-strike hang-up logic | Gauge UI (Need vs Coping) \+ full-screen dropped call animation | `need_pct`, `coping_pct`, `hung_up` |
| **F06 Multilingual Support** | Wire Mayura v1 engine with localized financial codemix terms | Multi-language selector pill bar (Hinglish, Hindi, Telugu, Tamil, English) | `language` param in body |
| **F07 Viral Autopsy Export** | Calculate session stats \+ select harshest roast audio snippet base64 | Thermal-receipt receipt UI \+ HTML-to-Image PNG download \+ audio save | `GET /api/autopsy/:session_id` |
| **Deployment & Infra** | Deploy axum container to Railway/Fly.io \+ configure CORS & SARVAM\_API\_KEY | Deploy React bundle to Vercel \+ set `VITE_API_BASE_URL` | Live Production HTTPS URLs |
| **Leaderboard, README & Demo** | Draft technical architecture flow & local API testing steps in README | Publish daily X/LinkedIn posts (up to 5/day), complete feedback form, film demo | Public Repository \+ Live URLs |

# **Section 3\. Person 1 Playbook — Backend, Sarvam Pipeline & Grounding**

## **Scope & Responsibilities**

Own all backend infrastructure within `server/`. Accountable for the Sarvam API integrations, deterministic grounding validation, in-memory DashMap session state, and cloud hosting.

## **Model Routing**

* **Kimi k3.1 / GLM 5.3:** Axum routing, DashMap state synchronization, Sarvam REST wrappers, transaction validation logic, and multipart upload handlers.  
* **DeepSeek V4.1 Flash 1214:** Generating the 2 realistic Indian statement JSON samples, writing unit tests for 422 edge cases, and Docker multi-stage build optimization.

## **Day-by-Day Sprint Checklist**

* **Day 1 (Dec 25 — Kickoff):**  
  * Initialize the public repository, commit baseline `PRD.md`, and scaffold `server/` with `axum`, `tokio`, and `tower-http` (permissive CORS).  
  * Implement `GET /api/health` and `GET /api/samples` featuring 2 authentic datasets (2 AM Hostel UPI & Weekend Impulse Spender).  
  * Test SARVAM\_API\_KEY connectivity via a minimal script and deploy the live container to Railway/Fly.io.  
  * Provide the production API base URL to Person 2\.  
* **Day 2 (Dec 26):**  
  * Implement `POST /api/parse-statement` wrapping Sarvam Vision Document AI.  
  * Build deterministic validator in `src/grounding.rs`: extract valid INR values, compute transaction regret scores, select top 3 targets, and return `422 UNREADABLE_STATEMENT` on non-financial or blurry uploads.  
  * Implement 60-minute in-memory session cleanup to guarantee zero persistent PII.  
* **Day 3 (Dec 27):**  
  * Implement `POST /api/clone-voice`, verifying `consent_confirmed == true` and wiring Sarvam Instant Voice Cloning with Bulbul persona fallback.  
  * Implement `POST /api/call/start` and `POST /api/call/turn` chaining Saaras v4 (`mode="codemix"`) \-\> Sarvam Prism \-\> Sarvam 105B (grounded on `active_txn_id`) \-\> TTS base64 audio.  
  * Implement 2-strike hang-up rule (`coping_pct > 65` on two turns sets `hung_up = true`).  
* **Day 4 (Dec 28):**  
  * Add Mayura (`mayura:v1`) support for Hinglish, Hindi, Telugu, Tamil, and English.  
  * Implement `GET /api/autopsy/:session_id` computing total impulse damage, worst financial transaction, and extracting `harshest_audio_b64`.  
  * Add defensive fallbacks for empty audio payloads, Prism timeouts, and oversized files so the API never throws unhandled 500s.  
* **Day 5 (Dec 29 — Submission):**  
  * Freeze the backend codebase by 4:00 PM IST.  
  * Write the Architecture and API Setup documentation in `README.md`.  
  * Run full end-to-end integration smoke tests alongside Person 2 prior to video recording.

## **Person 1 Starter Prompt**

```
Read PRD.md carefully. You are building ONLY the server/ directory (Person 1 Backend Track) in Rust using axum, tokio, reqwest, serde, serde_json, tower-http (permissive CORS), dashmap, uuid, and dotenvy. Keep Rust flat and simple: concrete structs, a single AppError enum implementing IntoResponse, and Arc<AppState>. Do not touch web/.
Step 1 deliverables:
1. Initialize Cargo.toml and server/src/main.rs listening on PORT env var (default 8080).
2. Implement GET /api/health and GET /api/samples with 2 realistic Indian datasets (2 AM Hostel UPI with Swiggy/Blinkit/Rapido/OTT and Weekend Impulse Spender) matching PRD Section 5.1 TransactionItem schema exactly.
3. Add server/src/sarvam.rs reading SARVAM_API_KEY from env with clean placeholder helpers ready for exact Sarvam API endpoints, plus a working smoke test endpoint.
4. Provide a minimal Dockerfile for Railway/Fly.io deployment.
Run cargo check mental verification on every type and keep all JSON field names identical to PRD Section 5.
```

# **Section 4\. Person 2 Playbook — Frontend, Live Call UX, Viral Export & Growth**

## **Scope & Responsibilities**

Own the entire application UI in `web/` and growth artifacts in `marketing/`. Accountable for cross-browser microphone streaming, audio playback, high-converting mobile call UX, social media momentum, and the demo video.

## **Model Routing**

* **Kimi k3.1 / GLM 5.3:** MediaRecorder audio capture across iOS Safari and Android Chrome, Web Audio API waveform visualizer, 3-screen finite state management, and HTML-to-Image canvas export.  
* **DeepSeek V4.1 Flash 1214:** Dark-mode Tailwind iOS incoming call interface, thermal-receipt CSS, warning banners, micro-interactions, and daily X/LinkedIn growth posts.

## **Day-by-Day Sprint Checklist**

* **Day 1 (Dec 25 — Kickoff):**  
  * Scaffold `web/` using React, Vite, TypeScript, and Tailwind CSS. Create `src/mocks/apiMock.ts` matching PRD Section 5 payloads.  
  * Deploy the frontend skeleton to Vercel to establish a public live link on Day 1\.  
  * Publish the Day 1 build-in-public kickoff post on X, tagging `@SarvamAI` and `@SarvamForDevs`.  
* **Day 2 (Dec 26):**  
  * Build Screen 1 (Drop & Clone): statement drag-and-drop zone, one-click sample buttons, 422 refusal banner, voice consent checkbox, 10s recording widget, persona cards, and language pills.  
  * Point Screen 1 to Person 1's live `/api/samples` and `/api/parse-statement` endpoints.  
  * Post Day 2 video: raw Indian UPI/Swiggy PDF statement parsing into highlighted financial regret cards.  
* **Day 3 (Dec 27):**  
  * Build Screen 2 (Live Call): dark-mode incoming call screen ("You (Dec 2027\) · Bank Balance: ₹43"), vibration/ringtone simulation, Answer button, audio playback with dynamic waveform, active transaction card, hold-to-talk mic button, text fallback, and Excuse-O-Meter gauge with hang-up modal.  
  * Set `VITE_USE_MOCK=false` to connect directly to Person 1's live `/api/call/start` and `/api/call/turn`.  
  * Share Day 3 viral clip: audio demonstration of user's cloned voice calling them out on late-night food orders.  
* **Day 4 (Dec 28):**  
  * Build Screen 3 (2027 Autopsy): thermal receipt UI with jagged paper edges, PNG export via `html-to-image`, 15-second roast audio download, and reset button.  
  * Conduct mobile QA on iOS Safari and Android Chrome to verify audio autoplay and microphone permissions.  
  * Post Day 4 teaser: Excuse-O-Meter rejecting a live justification and rendering the final receipt.  
* **Day 5 (Dec 29 — Submission):**  
  * Fill out the Sarvam product feedback form for bonus leaderboard points.  
  * Finalize the repository `README.md` (GIFs, project description, live deployment links) and submit the entry.  
  * Record and edit the 45-second demo skit: showing incoming call notification, answering, getting roasted by future self, and generating the viral autopsy receipt.

## **Person 2 Starter Prompt**

```
Read PRD.md carefully. You are building ONLY the web/ directory (Person 2 Frontend Track) using React, TypeScript, Vite, and Tailwind CSS. Do not touch server/.
Step 1 deliverables:
1. Create a clean mobile-first dark-mode app shell with 3 screens: SetupScreen, CallScreen, and AutopsyScreen.
2. Create web/src/api/client.ts with a VITE_USE_MOCK toggle (default true) backed by web/src/mocks/apiMock.ts returning exact PRD Section 5 JSON shapes so every screen works end-to-end immediately before backend integration.
3. Build SetupScreen with: 2 one-click Indian sample statement cards, PDF/image upload dropzone, consent checkbox + 10-second MediaRecorder voice recorder (with WebM/MP4 fallback), Bulbul persona fallback cards (Furious CA Uncle, Disappointed Dad), and language selector pills (Hinglish, Hindi, Telugu, Tamil, English).
Keep Tailwind styling crisp, high-contrast, and designed to look great in vertical 9:16 screen recordings.
```

# **Section 5\. Daily Sync Checkpoints & Integration Protocol**

## **Daily Schedule**

| Sync Time | Focus | Primary Objective | Exit Criteria |
| :---- | :---- | :---- | :---- |
| **12:00 PM IST** | Contract & Build Alignment | Review active blockers, verify schema adherence, and confirm clean builds | Zero local build failures; zero unannounced schema updates |
| **9:00 PM IST** | Integration & Deployment | Merge code to `main`, verify live Railway \+ Vercel pipeline, and confirm social posts | Both platforms healthy on live URLs; daily commit logged; post published |

## **Strict Contract Freeze Rule**

Never change, rename, or omit any JSON field established in PRD Section 5 without prior approval from both teammates. If an update is required, update `docs/PRD.md` on a shared PR first before altering either frontend or backend code.

# **Section 6\. Future Scaling & Stack Swaps**

Whenever introducing new features (F08+) or substituting underlying technologies post-hackathon, execute this three-step boundary protocol:

* **Step 1 — Contract Specification:** Add the proposed feature to PRD Section 4 with its operational flag set to `ON`. Define and lock all request and response schemas in PRD Section 5\.  
* **Step 2 — Independent Execution:** Person 1 builds the data processing, AI pipelines, and API handlers in `server/`. Person 2 implements the UI components and test fixtures inside `web/src/mocks/`.  
* **Step 3 — Isolated Stack Migration:** If migrating the backend (e.g., Rust to Go or Node.js) or the frontend (e.g., React to Flutter or React Native), only the owner of that layer touches their respective directory. As long as the HTTP and JSON specifications in PRD Section 5 remain unchanged, the adjacent system continues functioning without modification.

