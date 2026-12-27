# **Product Requirements Document (PRD): Call From Broke You (2027)**

Customizable Living Specification — Edit Section 0 (Living Configuration) and Section 4 (Feature Registry) whenever you add features, swap the tech stack, or switch AI coding models so your entire team and coding agents stay synced. Companion doc: Call From Broke You (2027) — 2-Person Work Division.

# **Section 0\. Living Configuration (Control Panel — Edit Here First)**

| Field | Current Setting | Customizable / Swap Notes |
| :---- | :---- | :---- |
| Product Name | Call From Broke You (2027) | Rename freely |
| Version | v0.1 — Hackathon MVP | Bump on feature drops (v0.2, v1.0) |
| Target Track | Save More Money (Resolution 03\) | Switchable post-hackathon |
| Active Backend Stack | Preset A: Rust (axum \+ tokio \+ reqwest \+ serde) | Swappable to Preset B (Next.js API), Preset C (Go chi), or Preset D (Python FastAPI) via Section 2 |
| Active Frontend Stack | React \+ TypeScript \+ Vite \+ Tailwind CSS (Web) | Swappable to Next.js, SvelteKit, or Flutter without breaking Section 5 API contracts |
| Storage Layer | In-memory session map (DashMap, 60-min TTL) | Swappable to SQLite / PostgreSQL later for user accounts and history |
| Active Vibe-Coding Models | Kimi k3.1, GLM 5.3, DeepSeek V4.1 Flash 1214 | See Section 7 for task-routing and prompt handoff rules |
| Active Feature Flags | F01, F02, F03, F04, F05, F06, F07 | Toggle ON / OFF in Section 4 |
| Hosting Target | Backend: Railway / Fly.io; Frontend: Vercel / Cloudflare Pages | Any Docker-compatible host works for Rust |
| Submission Deadline | Midnight between 29 Dec and 30 Dec 2026 IST | Daily GitHub commits \+ social posts build leaderboard streak |

# **Section 1\. Product Overview & Winning Edge**

## **One-liner**

A voice-first financial interrogation app where your own AI-cloned voice from December 2027 calls you to cross-examine your actual UPI, Swiggy, and Blinkit spending live—highlighting the exact statement line item and scoring every excuse in real time.

## **Core Differentiators**

* **Interactive voice confrontation, not a passive monologue:** Moves beyond one-way spend roasts and static bill checkers by putting the user on a live 3-round phone call with their stressed future self.  
* **Strict source grounding (zero-hallucination rule):** Every rupee figure, merchant name, and timestamp spoken by Future-You must map to a verified row ID from the parsed document.  
* **Explicit refusal over guessing:** If the user uploads a blurry image, non-financial screenshot, or illegible scan, the backend cleanly refuses with HTTP 422 instead of fabricating transactions.  
* **Built-in viral export:** The end screen produces a downloadable thermal-receipt PNG ("2027 Financial Autopsy") and a downloadable 15-second audio clip of Future-You roasting the single worst transaction, ready to post directly to X, LinkedIn, or Reels.

# **Section 2\. Pluggable Tech Stack Architecture**

The frontend and backend communicate strictly through the JSON contracts defined in Section 5\. This strict decoupling ensures that engineering teams can swap either side of the stack at any time without rewriting core product logic or synchronization behaviors.

## **Preset A — Rust Backend \+ React Web Frontend (Current Active Default)**

* **Backend (server/):** Rust utilizing `axum`, `tokio`, `reqwest`, `serde`, `serde_json`, `tower-http`, `dashmap`, `uuid`, and `dotenvy`. Compile-time serde data structures act as a deterministic verification firewall, systematically preventing malformed LLM JSON or ungrounded transaction IDs from escaping to the client.  
* **Frontend (web/):** React \+ TypeScript \+ Vite \+ Tailwind CSS. Provides rapid browser `MediaRecorder` audio capture, high-fidelity Web Audio API visual waveforms, an edge-to-edge mobile-first incoming call interface, and client-side thermal receipt image generation via HTML-to-Canvas rendering.

## **Swap Presets Matrix**

| Preset | Backend | Frontend | When to Switch |
| :---- | :---- | :---- | :---- |
| Preset A (Active) | Rust (axum) | React \+ Vite \+ Tailwind | Best for strict verification, fast audio proxying, and standout engineering craft |
| Preset B (Fastest Ship) | Next.js Route Handlers (TS) | Next.js App Router \+ Tailwind | Switch if Rust compile times slow you down near deadline; single Vercel deploy |
| Preset C (Mobile Native) | Rust (axum) or Go (chi) | Flutter | Switch post-hackathon for OS call notifications or local SMS/UPI parsing |
| Preset D (Python AI) | FastAPI (Pydantic) | React / Next.js | Switch if adding heavy Python audio/ML pipelines later |

# **Section 3\. Sarvam AI Stack & Zero-Crash Fallback Matrix**

**Security Note:** Keep `SARVAM_API_KEY` strictly on the backend runtime environment. Never expose API keys or secrets in frontend client-side bundles.

| Layer | Sarvam Product / Model | Primary Job | Mandatory Fallback |
| :---- | :---- | :---- | :---- |
| Document Parsing | Sarvam Vision (`sarvam-vision-v1`) | Extract date, time, merchant, INR amount, and category from UPI/bank/Swiggy PDFs or screenshots | Return clean 422 UNREADABLE\_STATEMENT on unreadable files; always keep 2 pre-parsed sample statements ready |
| Voice Synthesis | Instant Voice Cloning \+ Bulbul v4 Flash (`bulbul:v4-flash`) | Clone user voice from a 10-second consent clip across Indian languages | 1-click switch to preset Bulbul personas (Furious CA Uncle, Disappointed Dad, Sarcastic Future-You) |
| Speech Recognition | Saaras v4 (`saaras:v4`, `mode="codemix"`) | Transcribe live Hinglish/Tenglish/Tanglish excuses; pass parsed merchant names in keyterms | Provide a "Type Excuse Instead" fallback input if mic permission fails |
| Interrogation Brain | Sarvam 105B (`sarvam-105b`) | Generate sharp 1-2 sentence roasts and follow-ups grounded strictly in `transaction_id` | Deterministic template fallback using verified parsed fields if JSON schema check fails |
| Excuse Scoring | Sarvam Prism (Decisions API) | Output `need_pct` vs `coping_pct` (0-100) for the live Excuse-O-Meter | Secondary 105B structured-JSON rubric call if Prism times out |
| Localization | Mayura (`mayura:v1`) | Adapt call lines and receipt labels across Hinglish, Hindi, Telugu, Tamil, and English | Default cleanly to Hinglish/English on translation error |

# **Section 4\. Modular Feature Registry (Toggle ON / OFF & Extend Here)**

*Operational Rule:* AI coding agents must strictly implement only features flagged as `ON`. Append new rows (`F11+`) when proposing future functional scopes.

| ID | Feature Name | Phase | Flag | Primary Owner | Description & Acceptance Criteria |
| :---- | :---- | :---- | :---- | :---- | :---- |
| F01 | Sample Statement Loader | MVP | ON | Person 1 \+ Person 2 | 2 realistic preloaded Indian datasets (2 AM Hostel UPI & Weekend Impulse Spender) loading in under 1 second with zero upload required |
| F02 | Statement Upload & Grounding Validator | MVP | ON | Person 1 | Accepts PDF/PNG/JPG \-\> Sarvam Vision \-\> validates numeric INR amounts & merchants \-\> returns 422 refusal on non-financial/blurry uploads |
| F03 | 10s Voice Clone \+ Persona Fallback | MVP | ON | Person 1 \+ Person 2 | Explicit self-consent checkbox \+ 10s mic recorder \-\> voice clone ID; instant skip to preset Bulbul personas |
| F04 | Incoming Call UI & 3-Round Interrogation | MVP | ON | Person 2 \+ Person 1 | Full-screen dark ringing UI ("You (Dec 2027\) · ₹43 left"), live waveform, red highlight on active `transaction_id`, hold-to-talk defence mic |
| F05 | Live Prism Excuse-O-Meter & Hang-Up | MVP | ON | Person 1 \+ Person 2 | Animated Need % vs Coping % gauge; two strikes (`coping_pct > 65`) triggers dramatic hang-up |
| F06 | Multilingual Switcher | MVP | ON | Person 1 \+ Person 2 | Supports Hinglish, Hindi, Telugu, Tamil, and English across STT, LLM, and TTS |
| F07 | Viral Autopsy Export (PNG \+ Audio) | MVP | ON | Person 2 | Thermal-receipt PNG download (total impulse INR, worst timestamp, Coping Score, 1 grounded monthly INR cap) \+ downloadable 15s roast audio clip |
| F08 | Screenshot Crop-Diff Highlight | Stretch | OFF | Person 1 \+ Person 2 | Displays red bounding-box crop from the original uploaded statement right inside the call screen |
| F09 | 2027 Compound Loss Ticker | Stretch | OFF | Person 2 | Shows what impulse spends would be worth by Dec 2027 at 12% SIP return |
| F10 | Shareable Public Roast Link | Future | OFF | Person 1 \+ Person 2 | Persist anonymized autopsy card \+ audio clip (SQLite/R2) for `/r/{slug}` share links with OpenGraph previews |
| F11 | \[Custom Feature Slot\] | Future | OFF | TBD | Define user trigger, API contract delta, and UI behavior here before prompting coding agents |

# **Section 5\. Stack-Agnostic API & Data Contracts**

Freezing these contracts enables Person 1 (Backend) and Person 2 (Frontend) to build concurrently from Hour 1 while providing zero-friction stack transitions in the future.

## **Data Schemas**

### **1\. TransactionItem**

```
{
  "id": "txn_01HZ",
  "timestamp": "2026-12-18T02:14:00Z",
  "merchant": "Blinkit Commerce",
  "amount_inr": 842.00,
  "category": "Late Night Munchies",
  "regret_score": 0.88,
  "raw_line": "UPI/23910293/Blinkit/842.00/Payment to Blinkit"
}
```

### **2\. CallSessionState**

```
{
  "session_id": "sess_99a8bc4e",
  "language": "hinglish",
  "voice_mode": "cloned",
  "voice_id": "sarvam_clone_38102",
  "transactions": [
    {
      "id": "txn_01HZ",
      "timestamp": "2026-12-18T02:14:00Z",
      "merchant": "Blinkit Commerce",
      "amount_inr": 842.00,
      "category": "Late Night Munchies",
      "regret_score": 0.88,
      "raw_line": "UPI/23910293/Blinkit/842.00/Payment to Blinkit"
    }
  ],
  "target_txn_ids": ["txn_01HZ", "txn_02JK", "txn_03LM"],
  "current_round": 1,
  "strikes": 0,
  "status": "in_call",
  "transcript": [
    {
      "speaker": "future_you",
      "round": 1,
      "text": "Blinkit at 2:14 AM for 842 rupees? What critical life problem were you solving with cheese puffs?"
    }
  ],
  "harshest_audio_b64": "UklGRiQAAABXQVZFZm10..."
}
```

## **REST Endpoints Matrix**

| Endpoint | Method | Request Payload | Response Payload |
| :---- | :---- | :---- | :---- |
| `/api/health` | GET | None | `{ "status": "ok", "stack": "rust-axum", "features": ["F01", "F02", "F03", "F04", "F05", "F06", "F07"] }` |
| `/api/samples` | GET | None | `{ "samples": [{ "id": "hostel_late_night", "label": "2 AM Hostel UPI Spender", "transactions": [...] }] }` |
| `/api/parse-statement` | POST | `multipart/form-data (file) OR { "sample_id": "hostel_late_night" }` | **200 OK:** `{ "session_id": "sess_...", "transactions": [...], "top_targets": ["txn_1", ...], "total_impulse_inr": 3410.50 }`**422 Unprocessable:** `{ "error": "UNREADABLE_STATEMENT", "message": "Failed to parse clear financial ledger lines." }` |
| `/api/clone-voice` | POST | `multipart/form-data (session_id, audio, consent_confirmed=true) OR { "session_id": "...", "persona": "ca_uncle" }` | **200 OK:** `{ "voice_mode": "cloned", "voice_id": "voice_..." }` |
| `/api/call/start` | POST | `{ "session_id": "sess_...", "language": "hinglish" }` | **200 OK:** `{ "round": 1, "active_txn_id": "txn_01HZ", "roast_text": "...", "audio_b64": "...", "audio_mime": "audio/wav" }` |
| `/api/call/turn` | POST | `multipart/form-data (session_id, audio) OR { "session_id": "...", "text_excuse": "..." }` | **200 OK:** `{ "user_transcript": "...", "need_pct": 15, "coping_pct": 85, "strike_added": true, "strikes_total": 1, "call_ended": false, "hung_up": false, "next_txn_id": "txn_02JK", "reply_text": "...", "audio_b64": "..." }` |
| `/api/autopsy/:session_id` | GET | None | **200 OK:** `{ "total_impulse_inr": 4820.00, "worst_txn": { ... }, "avg_coping_pct": 78, "recommended_cap_inr": 1200, "verdict_title": "Chronic Convenience Addict", "harshest_roast_text": "...", "harshest_audio_b64": "..." }` |

# **Section 6\. 3-Screen User Flow & Hard Deterministic Grounding Rules**

## **3-Screen Flow Architecture**

* **Screen 1 — Drop & Clone:** User uploads a statement file (PDF/PNG/JPG) or clicks an instant sample. User checks the mandatory biometric consent box and records a 10-second reference mic clip (or taps a fallback Bulbul persona: Furious CA Uncle, Disappointed Dad, Sarcastic Future-You). User selects the language (Hinglish/Hindi/Tamil/Telugu/English) and taps "Expect Call From 2027".  
* **Screen 2 — Live Call Interrogation:** Dark mobile phone UI shows an incoming call state: *"Incoming Call: You (Dec 2027\) · Bank Balance: ₹43"*. Answering triggers an active voice waveform. The statement appears on-screen, highlighting the active interrogation line item in bright red. The user holds "Defend Yourself" to stream their excuse. The Sarvam Prism Excuse-O-Meter animates live (Need % vs Coping %). The call ends after 3 successful rounds or terminates prematurely with a hang-up if the user incurs 2 strikes (`coping_pct > 65`).  
* **Screen 3 — Financial Autopsy:** Displays a high-contrast thermal-receipt card showing: Total Impulse Rupee Loss, the Worst Transacted Hour, Coping Ratio, and an unbending monthly spending cap. CTAs include: "Download Autopsy Receipt PNG", "Download 15s Roast Audio", and "Try Another Statement".

## **Hard Deterministic Grounding Rules**

* **Rule 1: No Invented Figures:** Before invoking TTS, the backend validates that any rupee value, timestamp, or merchant cited by Sarvam 105B strictly matches the row corresponding to `active_txn_id`. Ungrounded values force one constrained LLM retry before falling back to a deterministic, schema-safe template string.  
* **Rule 2: Strict Consent Gate:** `/api/clone-voice` immediately rejects any voice recording if `consent_confirmed` is missing or false, returning HTTP 400\.  
* **Rule 3: Ephemeral RAM Processing:** Uploaded statement files, extracted text, and voice clips reside exclusively in memory with a rolling 60-minute DashMap TTL. No private user data is ever written to persistent disk.

# **Section 7\. Multi-Model Vibe-Coding Playbook**

## **Model Routing Matrix**

| Model | Best Used For | Avoid Using For |
| :---- | :---- | :---- |
| Kimi k3.1 / GLM 5.3 | Initial repo scaffolding, Rust axum router & serde schemas, Sarvam API client wrappers, React audio/call state machine, cross-file debugging | Repetitive micro CSS edits |
| DeepSeek V4.1 Flash 1214 | Fast Tailwind styling tweaks, thermal-receipt layout polish, realistic sample JSON statements, isolated component refactors, README & social post drafts | Complex multi-file Rust lifetime/async architecture |

## **Rust Vibe-Coding Guardrails**

* **Keep Rust Flat and Boring:** Use concrete types, standard structs, and a single `AppError` enum implementing Axum's `IntoResponse`. Share state strictly via `Arc<AppState>`. Completely avoid custom lifetimes, higher-ranked trait bounds, or complex procedural macros.  
* **Continuous Compilation Verification:** Execute `cargo check` after implementing every single route handler before progressing to downstream features.  
* **Zero Route Hallucination:** Never permit models to guess Sarvam REST endpoints or payload formats. Paste exact curl specifications from Sarvam's developer documentation directly into the prompt context.

## **Copy-Paste Change-Request Template**

```
Read PRD.md first. Do NOT break existing API contracts in Section 5 unless explicitly requested below.
CHANGE REQUEST:
- Action: [ADD FEATURE / MODIFY FEATURE / SWAP STACK / REFACTOR]
- Target ID or Section: [e.g., F08 or Section 2 Backend]
- What I want changed: [2-4 plain sentences]
- Constraints: Leave all OFF feature flags untouched. Update Section 0, Section 4, and Section 8 (Changelog) alongside code changes.
```

# **Section 8\. Version Changelog & Future Additions Log**

| Version | Date | Summary of Change | Tech Stack / Models Used |
| :---- | :---- | :---- | :---- |
| v0.1 | 25 Dec 2026 | Initial modular PRD created (Rust axum \+ React Web preset, F01-F07 MVP locked) | Rust \+ React / Kimi k3.1, GLM 5.3, DeepSeek V4.1 Flash 1214 |
| v0.2 | Date | Log future feature additions, flag toggles, or stack swaps here | TBD |

