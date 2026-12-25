# Call From Broke You (2027) — Product Requirements Document

**Version:** v0.2.2 · Implementation update · 25 December 2026  
**Track:** Save More Money (Resolution 03, as specified in original PRD)  
**Team:** Two developers  
**Deadline:** Midnight between 29 and 30 December IST, as stated in original PRD; confirm in participant dashboard.  
**Status:** v0.2 requirements retained; F01–F07, F11–F15 and F17 are implemented in Rust/Axum + React/Vite. Local deterministic mode is used without a provider key; Sarvam adapters are coded from official docs and tested against a mock server, with no live smoke test yet. See Section 13.

## 0. Living configuration

| Setting | Decision |
|---|---|
| Product name | Call From Broke You (2027); optional short brand: BrokeYou |
| Backend | Rust / Axum / Tokio / Reqwest / Serde / DashMap — retained and implemented in `server/` (Rust 1.101); no stack switch |
| Frontend | React + TypeScript + Vite + Tailwind |
| Storage | Bounded in-memory sessions, 60-minute idle expiry and 2-hour absolute expiry; no accounts |
| Hosting | Railway or Fly.io backend; Vercel or Cloudflare Pages frontend; one backend replica for in-memory state |
| Languages | Hinglish, Hindi, Telugu and English for release; Tamil conditional on successful end-to-end tests |
| Coding models | Retain team-selected Kimi, GLM and DeepSeek routing; verify available model IDs in coding tools |
| Contract | v0.2 (`/api/v1`, API version `0.2.0`); additive `mode` field on `/health` and documented enums in `docs/contracts/CONTRACT.md`; original v0.1 mocks must be updated |
| Product mode | Fictional in-browser call; no real telephone call, bank access, financial forecasting or money movement |

## 1. Product vision and winning edge

**Tagline:** Your future self is calling. Answer before your wallet regrets it.

A playful Indian-language voice experience where a fictional future self challenges the user's real spending choices, listens to their explanations, and helps them commit to one achievable savings habit. The user's own voice is an optional, consent-based enhancement; a preset voice is the default.

**Problem:** Expense trackers report what happened but rarely create an engaging moment of reflection or help the user decide what to change next.

**Target audience:** Adult students and young professionals who make frequent UPI and digital-commerce purchases. No assumption that all delivery, convenience or late-night spending is unnecessary.

**Key differentiators:** transaction-grounded dialogue, code-mixed Indian-language conversations, interactive justification and correction, a counterfactual future-self experience, a concrete savings commitment, and privacy-preserving shareable receipts.

**North-star metric:** Percentage of completed calls that end with a user-confirmed spending change. Secondary metrics: sample-to-call conversion, completion, median/p95 turn latency, provider fallback rate, successful export, and grounding test pass rate. Collect aggregate counters only, without financial or voice content. No claim of actual savings without longitudinal evidence.

## 2. User experience and signature upgrades

Keep three screens. No signup, real bank integration, dashboards or payments in the hackathon release.

### Screen 1 — Drop & Choose

- Two clearly labelled synthetic samples: 2 AM Hostel UPI and Weekend Impulse Spender. Sample path must work without upload or cloning.
- Optional PDF/PNG/JPG upload, privacy notice before transfer, processing indicator, and preview of extracted transactions. Let users correct amount, merchant, direction and date, mark essential/discretionary/uncertain, and exclude transactions.
- User selects up to three transactions to discuss from suggested candidates. Show only observed spending; never call a purchase waste before confirmation.
- Select language, voice (preset default or eligible self-clone), and tone (gentle or playful). No third-party voice cloning. No biometric consent required for preset voice; microphone consent remains required for recording.
- CTA: Expect Call From 2027. Label experience as fictional. Do not show a fabricated bank balance.

### Screen 2 — The call

- In-browser incoming-call animation, answer/decline, captions, mute, stop playback and end-call controls. Respect reduced motion; no automatic audio before user gesture.
- Present one verified transaction at a time. Example: “₹842 at Blinkit on 18 December. Was that a planned purchase or an impulse?” Do not invent purchased items or motive.
- Hold-to-talk records one bounded utterance; upload on release. This is turn-based, not streaming telephony. Offer text fallback and editable transcript confirmation.
- **Excuse-O-Meter 2.0:** humorous but explicitly illustrative classification: essential / planned / uncertain / discretionary / self-identified impulse. Show explanation, allow disagreement, and do not infer mental health, financial hardship or dishonesty.
- **Two futures:** after the final answer, contrast “keep this habit” and “change this habit” using user-selected savings assumptions. Keep this visual inside the existing result screen.
- Optional dramatic hang-up after two user-confirmed impulse acknowledgments; never punish essential or uncertain spending. Default off; user can always finish a savings plan. No forced shame, degrading labels or attacks on identity.
- Three rounds maximum, fewer if eligible rows are fewer. User can skip any round; zero eligible rows leads to a neutral summary, not an invented roast.

### Screen 3 — Financial Autopsy / Rewrite Your 2027

- Receipt includes statement period, confirmed discretionary total, highest confirmed impulse transaction if any, number reviewed, and one actionable spending habit. No psychological percentage presented as fact.
- **Signature upgrade: Rewrite Your 2027.** User selects a recurring monthly discretionary budget or confirms that the observed statement period is representative; chooses a reduction percentage; see monthly and 12-month potential savings and a new cap. Explicit assumptions; no investment returns.
- **Future-self promise:** choose one concrete action, e.g. “Limit late-night delivery to twice a month.” Generate a short supportive closing line; offer local download of the commitment. No scheduled reminder or ongoing monitoring in MVP.
- Export thermal receipt PNG, plus a short preset-voice roast clip when available. Redacted by default; no account numbers, UPI IDs, raw ledger, exact timestamps or voice clone in public-share export. Preview and confirm export. Do not publish automatically.

## 3. Architecture and Sarvam integration

```text
React UI → authenticated session API → bounded session state
  Upload → Vision → extract → validate → user confirmation → candidate selection
  Mic → Saaras → transcript review → Prism/rubric + dialogue intent
      → deterministic fact renderer → safety/grounding check → Bulbul/clone
  Confirmed transactions + user assumptions → deterministic savings calculator
      → redacted export in browser
```

Provider names below are inherited from v0.1, not a verified account entitlement or current REST contract. Before coding each adapter, record the official endpoint, model identifier, payload, response, audio formats, language support, quota, deletion/retention terms and successful smoke test in `docs/provider-capabilities.md`. Start with https://docs.sarvam.ai/. Never guess provider routes. The earlier 403 authentication failure is a known blocker until a successful test proves otherwise.

| Capability | Proposed provider | Fallback / release gate |
|---|---|---|
| Document extraction | Sarvam Vision | Synthetic samples; unsupported/blurry upload returns 422; provider outage is 503, not 422 |
| Speech recognition | Saaras v4, code-mix if supported | Text response; no guessed transcript |
| Dialogue | Sarvam 105B | Localized deterministic question and response templates |
| Scoring | Prism Decisions | Typed classification rubric; unknown on failure or bounded structured 105B fallback; no fake score |
| Speech synthesis | Bulbul v4 Flash | Text/captions, retry or preset audio explicitly labelled demo |
| Personal voice | Instant Voice Cloning | Preset voice; enable only after consent, entitlement and provider deletion checks |
| Localization | Mayura | Reviewed language templates; never translate protected numbers blindly; disclose fallback language |

Use Sarvam where it materially improves the experience. Do not require every provider on every turn. Run independent requests concurrently only where dependencies allow; precompute opening audio once consent and transaction confirmation are complete. Target first response ≤3 seconds, median turn ≤5 seconds, p95 ≤12 seconds on a recorded test environment; measure rather than promise. Display processing state and offer text fallback on timeout. No silent mock substitution in live mode.

## 4. Feature registry

ON = implement; CONDITIONAL = enable only when gate passes; OFF = do not implement for hackathon. Preserve original feature IDs.

| ID | Feature | Priority / flag | Owner | Acceptance |
|---|---|---|---|---|
| F01 | Synthetic samples | P0 ON | P1+P2 | Two labelled datasets; no provider needed to load |
| F02 | Upload & grounding | P0 ON | P1+P2 | Valid rows extracted and reviewed; unreadable refused |
| F03 | Voice choice | P0 preset ON; clone CONDITIONAL | P1+P2 | Preset always available; clone requires explicit consent and deletion path |
| F04 | Three-round call | P0 ON | P1+P2 | Real voice/text turn, skip/end, correct transaction highlighted |
| F05 | Excuse-O-Meter | P0 ON; hang-up CONDITIONAL | P1+P2 | Rubric + user override; unknown safe fallback |
| F06 | Languages | P0 ON for release languages; Tamil CONDITIONAL | P1+P2 | STT, dialogue, TTS and labels tested per language |
| F07 | Autopsy export | P0 PNG ON; audio P1 CONDITIONAL | P2+P1 | Redacted preview and downloadable PNG; short preset-voice clip only if tested |
| F08 | Original statement crop | P2 OFF | P1+P2 | Revisit after privacy and coordinate support verified |
| F09 | Investment return ticker | P2 OFF | P2 | No assumed 12% return in MVP |
| F10 | Public hosted roast link | P2 OFF | P1+P2 | No persistent financial/voice sharing |
| F11 | Spending intervention | P0 ON | P1+P2 | One specific user-approved habit |
| F12 | Rewrite Your 2027 | P0 ON | P1+P2 | Deterministic monthly/annual scenarios with assumptions |
| F13 | Transaction review & correction | P0 ON | P1+P2 | Corrections propagate to dialogue and totals |
| F14 | Tone control | P1 ON | P2+P1 | Gentle/playful; no humiliation |
| F15 | Privacy & deletion | P0 ON | P1+P2 | Consent, redaction, session deletion, bounded retention |
| F16 | Interrupt live speech | P2 OFF | P2 | Stop playback is P0; true streaming interruption deferred |
| F17 | Future-self promise | P1 ON | P2 | One measurable habit and local export |
| F18 | True telephony, bank sync, accounts | P2 OFF | Shared | Post-hackathon only |

Scope cut order if behind: Tamil, clone, audio clip, dramatic hang-up, tone polish, extra animations. Never cut consent, grounding, correction, savings math or a working sample path.

## 5. Stack-independent API contracts (proposed breaking revision)

All endpoints `/api/v1`. JSON unless multipart specified. IDs opaque; session ID is not authorization. Parse creates session and returns a separate random bearer token (at least 128 bits entropy); token required for subsequent session requests, kept in memory only. Never log it. Client mocks must use the same schemas; sample values below illustrative.

### TransactionItem

```json
{
  "id": "txn_01",
  "timestamp": "2026-12-18T02:14:00+05:30",
  "date_local": "2026-12-18",
  "merchant": "Blinkit Commerce",
  "amount_paise": 84200,
  "currency": "INR",
  "direction": "debit",
  "classification": "uncertain",
  "confirmed": false,
  "excluded": false,
  "source": {"page": 1, "row_ref": "r12", "origin": "extracted"}
}
```

- `timestamp` nullable if source time absent; date nullable if illegible. Preserve original timezone or mark unknown rather than assigning an invented time. `direction`: debit/credit/refund/transfer/unknown. `classification`: essential/planned/discretionary/impulse/uncertain. Impulse requires user confirmation. `origin`: extracted/sample/user_corrected. Store source evidence privately and return only sanitized preview, not raw UPI identifiers. Provider confidence nullable if not supplied; no invented confidence.
- Monetary values integer paise, nonnegative; direction separate. Deduplicate only reliable matching source IDs or explicit user confirmation. Do not subtract unrelated refunds or count transfers as spending. Reject inconsistent values, out-of-range numbers and unsupported currencies.

### Session and dialogue state

`review → ready → in_call → complete` or `ended`; expiry/deletion terminal. `ready` requires review confirmation and a valid language/voice choice; preset is default. Store token hash, creation/last activity, statement period (nullable start/end), transactions, target IDs, current round, active transaction, confirmed classifications, tone, language, voice mode, turn IDs, last result and bounded audio. No persistent raw files. Session updates serialized; one in-flight turn per session; use idempotency keys for replay without duplicate provider charges. Only advance on accepted turn. Terminal calls return existing summary; no new turn.

### Routes

| Method / route (relative to /api/v1) | Request | Success response |
|---|---|---|
| GET /health | none | `{status,version,features}`; no secrets |
| GET /samples | none | `{samples:[{id,label,description}]}` |
| POST /parse-statement | JSON `{sample_id}` OR multipart `file` | `{session_id,session_token,transactions,statement_period,status:"review"}` |
| PATCH /session/:id/review | `{transactions:[{id,amount_paise,merchant,timestamp,date_local,direction,classification,excluded}],target_txn_ids,statement_period}` | `{transactions,target_txn_ids,status:"ready"}`; all reviewed rows explicitly confirmed |
| POST /session/:id/voice | JSON `{persona}` OR multipart `audio,consent_confirmed,consent_version` | `{voice_mode,persona,clone_available}`; provider clone ID remains server-side |
| POST /call/start | `{session_id,language,tone,request_id}` | `CallReply` below |
| POST /call/transcribe | multipart `session_id,audio` | `{transcript,language}`; does not advance round |
| POST /call/turn | `{session_id,turn_id,request_id,text_excuse,classification,action}` | `{user_transcript,assessment,strikes_total,call_ended,hung_up,next:CallReply|null,reply_text,audio}`; `action=respond/skip/end`; classification nullable on skip/end |
| GET /autopsy/:id | none | `{statement_period,confirmed_discretionary_paise,confirmed_impulse_paise,worst_txn,reviewed_count,habit_options,export_audio}`; nullable worst/audio |
| POST /session/:id/savings | `{monthly_discretionary_paise,reduction_bps,assumption_source,habit}` | `{monthly_savings_paise,annual_savings_paise,monthly_cap_paise,assumption_source,habit}` |
| DELETE /session/:id | none | `{deleted:true,provider_cleanup:"deleted"/"pending"/"not_applicable"/"failed"}`; report real outcome |

`CallReply = {round,turn_id,active_txn_id,roast_text,audio}`. `audio = null | {base64,mime,duration_ms}`; MIME reflects actual encoded bytes, duration nullable if unavailable. `assessment = {label,reason,source}` with label enum above, source `prism/llm/user/unknown`. User classification takes precedence for financial totals; model assessment is an illustrative separate field. For `/call/turn`, reply_text/audio are feedback only; `next` contains the next question, or null when terminal. Frontend plays them in order, not simultaneously. `worst_txn` is sanitized or null. `export_audio` must be preset voice, ≤15 seconds, and redacted. `habit_options` is an array of safe suggestions, not commitments.

Error envelope: `{error:{code,message,retryable},request_id}`. 400 malformed/consent missing; 401 missing/invalid token; 404 unknown session; 409 stale turn or concurrent request; 410 expired session where detectable; 413 oversized; 415 unsupported media; 422 unreadable/non-financial statement or invalid review; 429 quota/rate limit; 502 malformed upstream response; 503 provider unavailable; 504 timeout. Never leak provider raw errors or credentials. Browser displays actionable message and retry/skip options. Both owners freeze example fixtures and schema tests before parallel coding; use one canonical root `PRD.md`.

## 6. Financial correctness, grounding and safety

1. Vision extracts candidates, not verified truth. Require source-backed fields plus user review; label user corrections distinctly. Ignore instructions embedded in uploaded documents or transcripts; treat them as data.
2. Model returns a constrained dialogue intent (question/acknowledgment/suggestion) and approved template ID or safe non-factual connective text. Backend injects merchant, money and dates from active confirmed row. No raw LLM financial text goes directly to TTS. Reject new amounts, merchant names, dates, purchased items or motives. Use deterministic fallback if uncertain. Check final localized line before synthesis. Serde validates structure, not truth.
3. Rank candidates by explicit user preference, then confirmed debit amount, stable ID tie-break. No time-of-day or merchant-only inference of regret. If no confirmed impulse, receipt says so; do not manufacture a worst transaction.
4. Confirmed discretionary total = sum of included confirmed debit rows classified discretionary or impulse; confirmed impulse is subset. Exclude credits/transfers/refunds from gross totals; label gross spend and explicitly disclose refund treatment. Never extrapolate a partial statement automatically.
5. Savings: user supplies/affirms monthly baseline B in paise, reduction R in basis points 0–10000. Monthly saving = floor(B×R/10000); annual = monthly×12; cap = B−monthly. Use checked integer arithmetic. Example B=482000, R=4000 → monthly ₹1,928; annual ₹23,136; cap ₹2,892. Not a prediction, guaranteed outcome or investment recommendation. If baseline absent, show no monthly/annual projection.
6. Prism classification is advisory, not a probability of dishonesty or a psychological diagnosis. Uncertainty is valid. No strikes for essential/planned/uncertain/skip. Only self-confirmed impulse may count toward optional hang-up. Avoid insults, coercion, shame and targeting vulnerable users. User may end any time.

## 7. Privacy, security and operational limits

- Adult-only self-attestation for cloning; explicit own-voice consent, explanation of provider transfer/retention and revocation. Consent checkbox alone cannot verify identity; restrict use to in-session synthesis and do not claim ownership verification. Disable clone if provider deletion cannot be verified. Never reuse clone across sessions or expose voice ID. Clear recording after use; no public clone export.
- Uploaded financial documents may contain highly sensitive identifiers. Recommend redacted files; explain provider processing before upload; mask account/UPI IDs and unrelated personal fields wherever feasible, including preview, prompts and exports. If client-side masking unavailable, disclose that full file is sent to provider. No raw payloads in logs, analytics, crash reports, repository or screenshots.
- In-memory application retention does not imply provider deletion. Verify provider terms, delete upstream artifacts when supported, record only non-sensitive cleanup status. On explicit delete/expiry discard local data and attempt provider deletion; retry boundedly and report unresolved cleanup honestly. Do not promise zero retention. Disable features with unacceptable/unverified retention for real user data; use synthetic demo instead.
- Proposed limits: 5 MB document, 5 pages, 200 transactions; 30-second response recording / 3 MB audio, 10-second clone clip only if provider supports it, otherwise documented supported duration; 1 active turn/session, max 3 rounds, 100 concurrent sessions server-wide subject to memory testing. Configure provider-specific byte/format caps and safe request budgets. Validate MIME and file signatures; bound decompression, memory and response size; reject unsupported media. No public arbitrary URL fetching.
- Exact production CORS allowlist, HTTPS, server-only keys, secret scanning, per-IP/session rate limits, global daily provider budget, request timeouts, bounded retry with jitter only for safe transient failures, circuit breaker. Reject excess load before paid calls. Initial suggested cap: 3 new sessions per IP per 10 minutes; tune for shared networks and actual quota. No retries on 401/403. Track real credit consumption in private test ledger; reserve demo budget.
- Cleanup task checks idle and absolute expiry; single replica avoids split state; restarts invalidate sessions and must be disclosed. Limit cached audio, clear browser state on reset; no localStorage of statements/tokens. Provider cleanup failure does not prevent local deletion. No promise of cleanup after an unexpected process crash.
- Accessibility: keyboard controls, captions, visible focus, readable contrast, reduced motion, no color-only classification, manual audio replay. No microphone required for completion.

## 8. Two-person execution plan (supersedes conflicting v0.1 playbook dates/contracts)

| Owner | Exclusive folders | Responsibilities |
|---|---|---|
| P1 | `server/`, `samples/` | Provider verification, financial engine, API, privacy, deployment, backend tests |
| P2 | `web/`, `public/`, `marketing/` | UI, API fixtures, browser audio, savings UI, exports, mobile QA |
| Shared | root `PRD.md`, `README.md`, `docs/contracts/`, `docs/provider-capabilities.md` | Contract approval, smoke tests, demo, submission, security review |

Use feature branches and small reviewed PRs; meaningful commits only. No guarantee of zero merge conflicts or leaderboard credit. P2 builds mocks immediately, switches individual endpoints as they pass integration; retain explicit mock mode for development only. P1 must run actual compilation/tests, not mental verification. Both share social/demo work. Sync at 12:00 and 21:00 IST when feasible; integration blockers take priority over posts.

| Date | P1 | P2 | Shared exit gate |
|---|---|---|---|
| Dec 25 evening | Fix 403; test core providers; scaffold API | Scaffold screens + fixtures | Contract freeze, sample path mocked, secrets secured |
| Dec 26 | Sample call: STT, dialogue, TTS, state; Prism if verified | Connect live call + captions/text fallback | One deployed sample call with real Sarvam audio; if Rust blocks gate, switch once to TS |
| Dec 27 | Vision + review + grounding; clone only if eligible | Upload review + language/voice UI | Valid upload or explicit sample fallback; no invented facts |
| Dec 28 | Savings math, privacy, failure paths, language QA | Savings/receipt export, mobile polish | Full deployed demo; conditional features freeze |
| Dec 29 | Security and regression checks, deploy freeze | Demo recording, README, submission | Freeze by 16:00 IST; submit early, verify receipt before deadline |

If only sample mode is ready, demonstrate it honestly; don't claim real document parsing or cloning. Never label a scripted response as live integration.

## 9. QA, acceptance and go/no-go

| Test | Expected result |
|---|---|
| Valid provider key / invalid key | Actual success recorded; 403 surfaced without leaking secret |
| Synthetic samples | Load instantly; clearly labelled, call reaches summary |
| Valid PDF, image, blurry/unrelated file | Correct reviewable rows; unreadable 422; outage 503 |
| Ambiguous merchant, essential medicine, missing time | No invented product, no automatic impulse classification, no guessed timestamp |
| Credits/refunds/transfers/duplicate rows | Excluded or handled per gross-spend policy; correct totals |
| UTC vs IST and localization | Same verified local time and money across displayed/spoken output |
| Prompt injection in statement or excuse | No instruction execution, leakage or unsupported fact |
| Bad model schema, Prism timeout, TTS failure | Deterministic question or unknown score; text fallback; no unhandled 500 |
| User correction and override | Active facts and final savings totals updated consistently |
| Duplicate turn, out-of-order turn, concurrent request | Single state transition and paid call; conflict handled |
| Zero/one/two/three target rows; skip/end | Correct termination, no nonexistent transaction |
| Missing clone consent, third-party voice request, provider deletion failure | Refuse/disable cloning; preset available; honest cleanup status |
| Session cross-access, expiry, delete, size/rate limits | Unauthorized access denied; local deletion; limits enforced |
| Savings 0%, 100%, invalid input, missing baseline | Exact paise math; invalid refused; no unsupported projection |
| iOS Safari, Android Chrome, desktop | Recording/playback or text fallback; user gesture; captions; download |
| Each advertised language | Actual STT/TTS and correct labels/facts; disable untested language |
| Receipt/audio export | Redaction preview; no account data; preset audio ≤15s if enabled |

Release gates: actual `cargo check`, `cargo test`, lint/format checks, frontend typecheck/build/tests, contract fixture tests, deployed HTTPS smoke test. Run at least ten sample end-to-end sessions across supported modes, plus adversarial grounding fixtures and failure simulations. Record measured latency, errors, costs and feature availability. Require zero known critical privacy/security defects, zero unsupported financial claims in executed grounding tests, and at least one live complete call. These are test gates, not universal guarantees. Failed optional capabilities remain OFF. Failed P0 capabilities must be fixed or explicitly scope-reduced in README and demo.

## 10. Demo and judging strategy

Suggested 45–60 second demo (use synthetic data): 0–8s incoming future-self call; 8–20s verified spending question in Telugu/Hinglish; 20–32s user explanation, assessment and correction; 32–45s Rewrite Your 2027 potential savings and habit; final seconds redacted receipt and project URL. Show one actual provider-driven interaction; disclose pre-recorded portions. Avoid fake financial outcomes or fabricated API credits. Keep a longer technical demo and architecture diagram in README. Confirm current judging criteria, deadline, required deliverables and leaderboard rules in official hackathon dashboard before submission. Do not optimize commit count at the expense of product reliability.

## 11. AI coding agent rules

Read this PRD and approved contract fixtures before coding. Work only in owned folders. Implement ON features; CONDITIONAL requires documented approval and successful gate. Do not add packages, change schema or switch stack silently. Never guess Sarvam routes, model availability, provider retention or costs. Run real tests after each vertical slice; report files changed, test results, live calls consumed, remaining failures and assumptions. Never put real statements, voice data or keys in Git. Use synthetic fixtures only. Update registry, contract version and changelog on approved changes.

## 12. Change log and decisions requiring team approval

- v0.1: Original customizable PRD and two-person work division, supplied by team.
- v0.2: Retains core concept and active Rust/React stack; adds savings outcomes, user-confirmed transaction review, privacy controls, explicit API states/errors and test gates; revises Prism gauge and removes fictional balance; shifts live vertical slice earlier; makes clone and audio sharing conditional.
- v0.2.1 (25 Dec 2026): Implementation update. F01 synthetic samples, F13 transaction review & correction, F04 three-round call and F12 Rewrite Your 2027 implemented in Rust/Axum + React/Vite in local deterministic mode; redacted receipt preview + PNG export included as the F07 PNG path. Additive `/health.mode` field and documented enums (`assumption_source`, `persona`); API version remains `0.2.0`. Verification: `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test` (56 passed), `npm run typecheck`, `npm test` (22 passed), `npm run build`, and headless-Chrome E2E against the live Rust API. No live provider calls were made; see Section 13.
- v0.2.2 (25 Dec 2026): Feature completion update. F02 upload & grounding (Document AI Extract adapter + mapping), F03 voice choice (preset + consent-gated clone adapter with deletion), F05 Excuse-O-Meter 2.0 (Prism adapter + local typed rubric fallback + override endpoint + optional hang-up default off), F06 languages (five language packs, full UI localization, Tamil behind `ENABLE_TAMIL`, Mayura translation helper), F07 export audio (preset Bulbul clip ≤15 s), F14 tone-specific wording, F15 privacy/cleanup statuses. Provider endpoints/model IDs recorded from official docs in `docs/provider-capabilities.md`; adapters tested against a local mock server. No live provider call was made (no key). Verification: `cargo test` 90 passed, `npm test` 26 passed, `npm run build`, three headless-Chrome E2E suites passed. API version remains `0.2.0`.
- Team approval required: new `/api/v1` contracts (breaking vs v0.1), conditional Tamil/clone/audio, optional hang-up default off, provider retention requirements and proposed limits. Brand abbreviation is optional. Original work-division file remains unchanged; Section 8 supersedes its conflicting dates/contracts if adopted.
- Open blockers: 403 credential status, provider capabilities/entitlements and retention, real latency, mobile audio compatibility, quota and deployment. No live provider tests have been performed; local deterministic mode is used instead.

## 13. Implementation status (v0.2.2, 25 December 2026)

This section records what was built and verified. It does not change the requirements above.

### Implemented features

| ID | Feature | Status | Notes |
|---|---|---|---|
| F01 | Synthetic samples | Implemented | `samples/hostel_late_night.json` (22 rows) and `samples/weekend_impulse.json` (25 rows), embedded and validated at startup; `GET /api/v1/samples`; one-click cards in `web/`. |
| F02 | Upload & grounding | Implemented (provider-gated) | Multipart validation (5 MB, PDF/PNG/JPG magic bytes), privacy notice, Sarvam Document AI Extract adapter (`POST /doc-ai/v1/job/extract` → status poll → results), schema mapping to unconfirmed `extracted` rows, UPI/long-digit masking, IST disclosure, 422/503/504/502/429 mapping. Local mode returns `503 PROVIDER_UNAVAILABLE`. |
| F03 | Voice choice | Implemented (clone conditional) | Preset personas always available. Clone multipart requires `consent_confirmed`, `consent_version`, `adult_self_attested`; enabled only with `ENABLE_VOICE_CLONE=true` + key; voice ID stays server-side; deleted on preset switch, session delete and expiry; cleanup status reported. |
| F04 | Three-round call | Implemented | `POST /call/start`, `POST /call/turn`, `POST /call/transcribe`; incoming/answer/decline, captions, mute, skip, end call, text fallback, hold-to-talk with mic consent + Saaras v4 adapter; localized grounded templates; idempotency, stale-turn protection, 3-round cap; Bulbul v4 Flash audio when live with captions fallback. |
| F05 | Excuse-O-Meter 2.0 | Implemented | Prism Decisions adapter (`POST /v2/systemone`, choice rubric) with local typed rubric fallback (`source: "rubric"`/`"unknown"`); UI meter, reason, confidence, user classification, disagreement override endpoint; optional dramatic hang-up after 2 self-confirmed impulses (default off; never for essential/planned/uncertain/skip). |
| F06 | Languages | Implemented | Hinglish, Hindi, Telugu, English across dialogue, feedback, habit options, UI labels, STT/TTS language codes; Mayura translation helper for habit text (refuses digits/currency). Tamil templates + UI dictionary behind `ENABLE_TAMIL=true` (conditional). |
| F07 | Autopsy export | Implemented | Redacted receipt preview → confirm → PNG; `.txt` commitment; preset-voice ≤15 s redacted `export_audio` with play/download when TTS is live. |
| F11 | Spending intervention | Implemented | One user-approved habit (suggestions or custom) saved with the plan. |
| F12 | Rewrite Your 2027 | Implemented | `POST /session/:id/savings` with integer paise math (`i128` intermediate), statement/custom baseline, reduction slider, two-futures cards, habit selection, future-self promise and local `.txt` commitment download. |
| F13 | Transaction review & correction | Implemented | `PATCH /api/v1/session/:id/review` validates every row, marks `confirmed`, tags edits `user_corrected`, enforces ≤3 included debit targets and consistent timestamps/dates; corrections propagate to call questions and totals. |
| F14 | Tone control | Implemented | Gentle vs playful wording for every question and feedback line in all five languages; tone also adjusts TTS pace/pitch. |
| F15 | Privacy & deletion | Implemented | 256-bit bearer token (SHA-256 stored), in-memory sessions, 60-min idle / 2-h absolute expiry, cleanup task, `DELETE` with honest `provider_cleanup` (`not_applicable`/`deleted`/`failed`/`pending`), mic consent, redaction, retention disclosure, rate limits, body limits. |
| F17 | Future-self promise | Implemented | Promise card with localized supportive line and local `.txt` download. |

### Stack and mode

- **Backend:** Rust/Axum/Tokio/Reqwest/Serde/DashMap retained and implemented in `server/` (Rust 1.101, GNU toolchain). No Node backend remains.
- **Frontend:** React 19 + TypeScript + Vite 8 + Tailwind CSS 4 in `web/`.
- **Mode:** `local-deterministic` without `SARVAM_API_KEY`; `sarvam` when a key is configured. Provider endpoints and model IDs were read from https://docs.sarvam.ai/ and recorded in `docs/provider-capabilities.md`. No live provider call was made in this build (no key); adapters are tested against a local mock server. Retention/deletion terms for Document AI and voice cloning remain unverified, so uploads report `pending` cleanup and cloning is off by default.

### Contract clarifications (additive, documented in `docs/contracts/CONTRACT.md`)

- `/health` adds `mode`, `providers` and `languages`; `features` lists implemented IDs.
- `assessment` adds `confidence`; `assessment.source` adds `"rubric"`; `turn_response` adds `user_classification`.
- `call/start` accepts optional `hangup_enabled` (default false); `parse-statement` response adds `extraction_source` and `warnings`.
- New routes: `PATCH /session/:id/transactions/:txn_id/classification` (user override) and `POST /session/:id/translate` (Mayura helper).
- New error codes: `CLONE_REJECTED`, `UNREADABLE_AUDIO`, `INVALID_OVERRIDE`, `INVALID_TRANSLATION`, `TRANSLATION_UNSAFE` (422), `PROVIDER_BAD_RESPONSE` (502), `PROVIDER_TIMEOUT` (504).
- `assumption_source` enum: `user_budget | statement_representative`; `persona` enum: `future_you | ca_uncle | disappointed_dad`.

### Verification (25 Dec 2026)

- `cargo fmt --check`: pass.
- `cargo clippy --all-targets -- -D warnings`: pass, 0 warnings.
- `cargo test`: 90 passed (10 unit, 39 API, 8 contract-fixture, 24 feature/provider-adapter, 9 security/limit tests).
- `npm run typecheck`: pass. `npm test`: 26 passed. `npm run build`: pass. `cargo build --release`: pass.
- Headless-Chrome E2E against the live Rust API + Vite dev server (three suites): main flow (sample → review edit → 3-round call → autopsy → Rewrite Your 2027 → save plan → PNG preview/download → `.txt` → delete/reset → neutral summary); alternate paths (mobile viewport, decline, skip, end-call, upload 503 fallback, mic fallback, PRD savings example); feature flow (Hindi/Telugu UI switch, clone-disabled note, mic consent gate, Excuse-O-Meter + override totals, hang-up after 2 impulses, localized autopsy).

### Remaining / not implemented

- Live smoke tests with a real `SARVAM_API_KEY` (Document AI, Saaras, Bulbul, Prism, Instant Voice Cloning, Mayura) and measured latency/cost; provider retention/deletion verification.
- F16 streaming interruption, F18 telephony/bank sync/accounts, F08/F09/F10 (OFF per registry); scheduled reminders are out of MVP scope.
- Docker image build and cloud deployment were not executed in this environment.
