# Call From Broke You (2027) — BrokeYou

> Your future self is calling. Answer before your wallet regrets it.

A fictional, in-browser call from December 2027 that challenges your real spending choices,
listens to your explanations, and helps you commit to one achievable savings habit.
No real phone call, no bank connection, no money movement.

**Track:** Save More Money (Resolution 03) · **Contract:** v0.2 (`/api/v1`) · **Build:** v0.2.2

![Setup screen](marketing/screenshots/01-setup.png)

## Feature status (PRD registry)

| ID | Feature | Status | What works |
|---|---|---|---|
| **F01** | Synthetic samples | ✅ Done | Two labelled datasets (`2 AM Hostel UPI`, `Weekend Impulse Spender`) served by `GET /api/v1/samples`; no provider, upload or cloning needed. |
| **F02** | Upload & grounding | ✅ Done (provider-gated) | PDF/PNG/JPG validation, privacy notice, **Sarvam Document AI Extract** adapter (job create → poll → results → schema mapping → unconfirmed `extracted` rows, UPI/long-digit masking, IST disclosure). Without `SARVAM_API_KEY` uploads return an honest `503`; unreadable → `422`, outage → `503`, timeout → `504`, bad response → `502`. |
| **F03** | Voice choice | ✅ Done (clone conditional) | Preset personas always available. Clone flow: explicit consent + adult self-attestation + 10 s clip → `POST /voices/create`; voice ID stays server-side; deleted on preset switch, session delete and expiry. Disabled unless `ENABLE_VOICE_CLONE=true` **and** a key is configured. |
| **F04** | Three-round call | ✅ Done | Incoming/answer/decline, captions, mute, skip, end call, text fallback, hold-to-talk with mic consent + Saaras v4 adapter, grounded localized questions, idempotency, stale-turn protection, 3-round cap. |
| **F05** | Excuse-O-Meter 2.0 | ✅ Done | Illustrative classification from **Sarvam Prism** (`POST /v2/systemone`) when live, otherwise a transparent local typed rubric (`source: "rubric"`/`"unknown"`). UI shows the 5-segment meter, reason, confidence, the user's own classification, and a "Disagree? Change my classification" override that updates totals. Optional dramatic hang-up after 2 self-confirmed impulses (default off; never for essential/planned/uncertain/skip). |
| **F06** | Languages | ✅ Done | Hinglish, Hindi, Telugu and English across dialogue, feedback, habit options, **UI labels**, STT/TTS language codes and the Mayura translation helper. Tamil templates + UI dictionary are implemented behind `ENABLE_TAMIL=true` (conditional on end-to-end provider tests). |
| **F07** | Autopsy export | ✅ Done | Redacted thermal-receipt preview → confirm → PNG download; `.txt` commitment download; preset-voice ≤15 s redacted roast clip (`export_audio`) with play/download when TTS is live. |
| **F11** | Spending intervention | ✅ Done | One user-approved habit (suggestions or custom) saved with the plan. |
| **F12** | Rewrite Your 2027 | ✅ Done | Exact integer-paise savings math, statement/custom baseline, reduction slider, keep-vs-change two futures, new monthly cap, explicit assumptions. |
| **F13** | Transaction review & correction | ✅ Done | Edit amount, merchant, date, direction, classification, exclusion; pick ≤3 debit targets; corrections propagate to questions and totals. |
| **F14** | Tone control | ✅ Done | Gentle vs playful wording for every question and feedback line in all five languages; tone also adjusts TTS pace/pitch. |
| **F15** | Privacy & deletion | ✅ Done | 256-bit bearer token (SHA-256 stored), in-memory sessions, 60-min idle / 2-h absolute expiry, cleanup task, `DELETE /session/:id` with honest `provider_cleanup` (`not_applicable`/`deleted`/`failed`/`pending`), mic consent, redaction, retention disclosure, rate limits, body limits. |
| **F17** | Future-self promise | ✅ Done | Promise card with localized supportive line and local `.txt` download. |

**Conditional / OFF per PRD:** F08 statement crop, F09 investment ticker, F10 public roast link, F16 live interruption, F18 telephony/bank sync/accounts. Tamil and voice cloning remain conditional flags.

## Screens

| Review & correct | The call + Excuse-O-Meter |
|---|---|
| ![Review](marketing/screenshots/02-review.png) | ![Call](marketing/screenshots/08-excuse-meter.png) |

| Autopsy + Rewrite Your 2027 | Exported receipt PNG |
|---|---|
| ![Autopsy](marketing/screenshots/05-autopsy-plan.png) | ![Receipt](marketing/sample-receipt.png) |

More: [hung-up state](marketing/screenshots/09-hung-up.png) · [Hindi UI](marketing/screenshots/10-hindi-ui.png) · [Hindi autopsy](marketing/screenshots/11-hindi-autopsy.png) · [mobile setup](marketing/screenshots/06-mobile-setup.png) · [mobile autopsy](marketing/screenshots/07-mobile-autopsy.png)

## Architecture

```text
React + TypeScript + Vite + Tailwind  (web/)
        │  fetch JSON / multipart, Bearer token in memory only
        ▼
Rust + Axum + Tokio + Serde + DashMap + Reqwest  (server/)
        │
        ├─ F01  samples/*.json (embedded, validated at startup)
        ├─ F02  upload → Document AI Extract job → poll → map → review
        ├─ F13  review validation → confirmed rows, targets, corrections
        ├─ F04  call state machine → tone/language templates → Bulbul TTS
        │        Saaras STT for hold-to-talk; captions fallback
        ├─ F05  Prism Decisions → local rubric fallback → override endpoint
        ├─ F06  five language packs + UI dictionary + Mayura helper
        ├─ F07  autopsy totals → redacted receipt PNG + preset export clip
        ├─ F12  integer-paise savings calculator
        └─ F15  expiry, delete, provider cleanup, rate limits, redaction
```

- **Backend:** Rust 1.101, Axum 0.8, Tokio, Serde, DashMap, Reqwest, SHA-256 token hashing, `multer` for bounded multipart. No database, no disk persistence.
- **Frontend:** React 19, TypeScript, Vite 8, Tailwind CSS 4, self-hosted Space Grotesk + JetBrains Mono. Bearer token lives in React state only (never `localStorage`).
- **Modes:** `local-deterministic` when `SARVAM_API_KEY` is absent (no provider calls, captions only, uploads/cloning return explicit `503`); `sarvam` when a key is configured. Provider endpoints and model IDs were read from https://docs.sarvam.ai/ and recorded in [`docs/provider-capabilities.md`](docs/provider-capabilities.md). **No live smoke test has been run** (no key was available); adapter behaviour is covered by tests against a local mock server.

### Repository layout

```text
PRD.md                          canonical PRD (v0.2 + implementation status)
sarvam idea 1 prd.markdown      original supplied PRD (unchanged)
README.md
docs/
  contracts/CONTRACT.md         implementation notes, state rules, additive fields, error codes
  contracts/examples.json       canonical fixtures validated by Rust tests
  provider-capabilities.md      recorded endpoints/models, fallbacks, retention caveats, enablement gate
samples/                        synthetic datasets (hostel_late_night, weekend_impulse)
server/                         Rust/Axum API, Dockerfile, tests
web/                            React/Vite/Tailwind app, tests
marketing/                      demo script, screenshots, sample receipt
```

## Quick start

**Prerequisites:** Rust (stable, tested with 1.101) and Node.js 22.18+ (tested with 24).

```powershell
# 1. API — http://127.0.0.1:8080
cd server
cargo run

# 2. Web — http://localhost:5173
cd web
npm install
npm run dev
```

Open <http://localhost:5173>. The frontend defaults to `http://127.0.0.1:8080/api/v1`.
Copy `server/.env.example` to `server/.env` or `web/.env.example` to `web/.env.local` to change
ports, CORS origins, limits, the API base URL, or to enable Sarvam providers:

| Variable | Default | Purpose |
|---|---|---|
| `SARVAM_API_KEY` | unset | Enables `mode: "sarvam"` (Document AI, Saaras, Bulbul, Prism, Mayura). Never logged. |
| `SARVAM_API_BASE_URL` | `https://api.sarvam.ai` | Override for a gateway or tests. |
| `ENABLE_VOICE_CLONE` | `false` | Enables Instant Voice Cloning when a key is present. |
| `ENABLE_TAMIL` | `false` | Enables Tamil (conditional on end-to-end provider tests). |
| `PROVIDER_TIMEOUT_MS` / `PROVIDER_MAX_RETRIES` | `12000` / `1` | Per-request timeout and bounded retries for transient errors. |
| `PROVIDER_POLL_INTERVAL_MS` / `PROVIDER_POLL_TIMEOUT_MS` | `1500` / `30000` | Document AI job polling. |
| `CORS_ORIGINS` | `http://localhost:5173,http://127.0.0.1:5173` | Exact allowlist. |
| `RATE_LIMIT_MAX_SESSIONS` / `MAX_SESSIONS` | `3` / `100` | New sessions per IP per 10 min / concurrent sessions. |

**Docker (API):** build from the repository root so `samples/` is available to `include_str!`:

```bash
docker build -f server/Dockerfile -t brokeyou-server .
docker run --rm -p 8080:8080 -e CORS_ORIGINS=https://your-frontend.example brokeyou-server
```

**Deploying the web app:** `npm run build` in `web/` emits `dist/`. Set
`VITE_API_BASE_URL=https://your-api.example/api/v1` at build time and add the frontend
origin to the server's `CORS_ORIGINS`.

## API summary (`/api/v1`)

| Method & route | Purpose |
|---|---|
| `GET /health` | `{status, version, features, mode, providers, languages}` — no secrets |
| `GET /samples` | Two synthetic sample summaries |
| `POST /parse-statement` | JSON `{sample_id}` or multipart `file` (Document AI Extract when live; `503` in local mode) |
| `PATCH /session/:id/review` | Confirm/correct all rows, choose ≤3 debit targets, set statement period |
| `POST /session/:id/voice` | Preset persona, or consent-gated clone multipart when enabled |
| `POST /call/start` | Start call → grounded `CallReply` (idempotent; optional `hangup_enabled`) |
| `POST /call/turn` | `respond` / `skip` / `end` → assessment, user classification, feedback, next question or terminal |
| `POST /call/transcribe` | Saaras v4 transcript when live; `503` in local mode (text fallback) |
| `PATCH /session/:id/transactions/:txn_id/classification` | User override of a classification; returns updated totals |
| `GET /autopsy/:id` | Confirmed totals, sanitized worst transaction, habit options, preset `export_audio` |
| `POST /session/:id/savings` | Deterministic monthly/annual savings and new cap |
| `POST /session/:id/translate` | Mayura translation of habit text (refuses digits/currency) |
| `DELETE /session/:id` | Wipe session + honest `provider_cleanup` status |

Full rules, state transitions, additive fields and error codes: [`docs/contracts/CONTRACT.md`](docs/contracts/CONTRACT.md).

## Checks

```powershell
# Backend
cd server
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test

# Frontend
cd ..\web
npm run typecheck
npm test
npm run build
```

**Last verified results (25 Dec 2026):**

| Check | Result |
|---|---|
| `cargo fmt --check` | pass |
| `cargo clippy --all-targets -- -D warnings` | pass, 0 warnings |
| `cargo test` | **90 passed, 0 failed** — 10 unit (extract/rubric), 39 API, 8 contract-fixture, 24 feature/provider-adapter, 9 security/limit tests |
| `npm run typecheck` | pass |
| `npm test` (Vitest) | **26 passed, 0 failed** (format, savings parity, target ranking, receipt redaction/layout, promise, UI localization completeness/placeholders) |
| `npm run build` | pass (Vite production build) |
| `cargo build --release` | pass |
| Browser E2E (headless Chrome, live Rust API + Vite) | pass — main flow, alternate paths (mobile, decline, skip, end, upload-503, mic fallback, PRD savings example), and feature flow (Hindi/Telugu UI switch, clone-disabled note, mic consent gate, Excuse-O-Meter + override totals, hang-up after 2 impulses, localized autopsy) |

What the tests cover: contract shapes and fixtures; auth/cross-session access; review
validation and correction propagation; 3-round ordering, skip/end, stale turns, idempotent
replay, prompt-injection resistance, localized templates, tone differences, missing-time
handling; Excuse-O-Meter rubric + Prism fallback + low confidence + override; hang-up
on/off and strike rules; Tamil flag; translation guards; autopsy totals excluding
credits/refunds/transfers/excluded rows; savings math; expiry, rate limits, capacity,
deletion, upload validation, provider error mapping, retries, clone create/use/delete,
export audio caching and ≤15 s limit, cleanup statuses, and error envelopes.

## Demo flow (60 seconds)

1. Open the app, pick **2 AM Hostel UPI** (synthetic, 22 rows).
2. In **Review & correct**, edit `txn_17` (e.g. amount `1000`, merchant `Blinkit`, classification `Impulse`), confirm review.
3. Choose language/tone/voice (optionally enable **Dramatic hang-up**), press **Expect Call From 2027**.
4. Answer the incoming call; respond to each grounded question. The **Excuse-O-Meter** shows an illustrative read; use **Disagree? Change my classification** to override.
5. Open the **2027 autopsy**: redacted receipt, confirmed totals, worst confirmed impulse (or "nothing to roast").
6. In **Rewrite Your 2027**, pick a baseline, move the reduction slider, compare **Keep this habit** vs **Change this habit**, choose a habit, save the plan.
7. **Download receipt PNG** → preview → confirm; download the commitment `.txt` (and roast `.wav` when TTS is live).
8. **Delete session & start over** to show in-memory cleanup and the honest provider cleanup status.

A fuller script is in [`marketing/demo-script.md`](marketing/demo-script.md).

## Privacy, grounding and safety decisions

- **No invented facts.** Questions are built from the active confirmed row only (amount, merchant, local date). Missing time is never guessed. No purchased items or motives are invented. User text is never executed as instructions; replies are fixed templates.
- **User classification wins.** `assessment` is illustrative (Prism or local rubric); `user_classification` drives totals. No psychological score, no shame language; hang-up is optional, default off, and only counts self-confirmed impulses.
- **Totals.** Confirmed discretionary = included confirmed debits classified `discretionary` or `impulse`; impulse is a subset. Credits, refunds, transfers and excluded rows never count; refunds are not netted. `worst_txn` is `null` when no impulse is confirmed.
- **Redaction.** Receipt model/PNG and export audio text contain no account numbers, UPI IDs, raw ledger lines, exact timestamps, session IDs or tokens. Extracted merchant strings mask UPI IDs and long digit runs. Export is previewed and confirmed; nothing is published.
- **Sessions.** In-memory only; 60-min idle and 2-h absolute expiry; tombstone returns `410` then `404`; explicit delete wipes data and reports provider cleanup honestly. Restarting the server invalidates sessions. Refreshing the browser clears its in-memory copy.
- **Honest mode.** Without a provider key the UI labels itself "Captions-only demo" and uploads/transcription/cloning return explicit `503` errors; audio is `null`. With a key, `GET /health` reports `mode: "sarvam"` and per-provider flags.

## Assumptions and open items

- **Provider integration:** endpoints/model IDs are recorded from official docs and adapters are tested against a local mock server, but **no live Sarvam call has been made** (no key). Retention/deletion terms for Document AI and voice cloning are unverified; uploads are reported as `pending` cleanup and cloning stays off by default.
- **Tamil:** templates, UI dictionary and provider language codes are implemented and tested locally; the flag stays off until end-to-end provider tests pass.
- **Receipt export language:** the receipt PNG/card stays English for shareability; the app chrome, call dialogue and feedback are localized in all five languages.
- **Docker:** the Dockerfile is provided but was not built in this environment (no Docker daemon available).
- **Deployment:** not deployed from this environment; hosting steps are documented above.
- **PRD:** `PRD.md` is the canonical copy with implementation-status sections; the original `sarvam idea 1 prd.markdown` is untouched.
