# API contract v0.2 — implementation notes

Base path: `/api/v1` · JSON unless multipart · canonical fixtures: [`examples.json`](./examples.json)

This file records how the Rust/Axum server implements PRD.md Section 5. It does not
change any field name from the PRD. Additive clarifications are listed below and are
covered by `server/tests/contract_fixtures.rs`.

## Additive fields and enums (documented, not silent)

| Item | Decision |
|---|---|
| `GET /health` | Returns `{status, version, features, mode, providers, languages}`. `mode` is `"local-deterministic"` without a provider key or `"sarvam"` when `SARVAM_API_KEY` is set. `features` lists implemented IDs: `["F01","F02","F03","F04","F05","F06","F07","F11","F12","F13","F14","F15","F17"]`. `providers` is `{vision, stt, tts, prism, mayura, clone}` booleans (no secrets). `languages` lists enabled languages (`tamil` only when `ENABLE_TAMIL=true`). |
| `assumption_source` | Enum: `"user_budget"` (user entered a monthly discretionary budget) or `"statement_representative"` (user confirmed the reviewed statement period is representative of a typical month). |
| `persona` | Enum: `"future_you"` (default), `"ca_uncle"`, `"disappointed_dad"`. Preset voices. |
| `audio` / `export_audio` | `null` in local deterministic mode. With a provider key: `{base64, mime:"audio/wav", duration_ms}` from Bulbul v4 Flash; `export_audio` is preset voice, redacted, ≤15 s, and `null` when there is no confirmed impulse or TTS fails. |
| `assessment` | `{label, reason, source, confidence}`. `source`: `"prism"` (Sarvam Prism, `confidence` 0..1), `"rubric"` (local typed rubric, `confidence: null`), `"unknown"` (no clear signal / skip / end). The user's own classification is returned separately as `user_classification` and always drives financial totals. |
| `turn_response.user_classification` | Additive: the user's chosen classification on `action=respond`; `null` on `skip`/`end`. |
| `call/start.hangup_enabled` | Additive optional boolean, default `false`. When `true`, two self-confirmed impulses (`classification: "impulse"` on `respond`) end the call with `hung_up: true`, `call_ended: true`, `next: null`. Essential/planned/discretionary/uncertain/skip never count. `strikes_total` counts self-confirmed impulses (0–2). |
| `parse-statement` response | Additive: `extraction_source: "sample" | "sarvam-vision"` and `warnings: string[]`. |
| `voice` response | `{voice_mode: "preset" | "clone", persona, clone_available}`. `"clone"` only when `ENABLE_VOICE_CLONE=true` and a provider key is configured; the provider voice ID is never returned. |
| `provider_cleanup` | `"not_applicable"` (no provider artifacts), `"deleted"` (cloned voice deleted), `"failed"` (voice deletion failed), or `"pending"` (Document AI upload exists; no documented delete endpoint). |

## State machine

`review → ready → in_call → complete` or `ended`; expiry/deletion are terminal.

| Endpoint | Allowed states | Notes |
|---|---|---|
| `PATCH /session/:id/review` | `review`, `ready` | Re-review is allowed while `ready`; every row must be included exactly once and is marked `confirmed: true`. |
| `POST /session/:id/voice` | `review`, `ready` | JSON `{persona}` selects a preset (and deletes any cloned voice for the session). Multipart clone requires `consent_confirmed=true`, `consent_version` and `adult_self_attested=true` (else `400 CONSENT_REQUIRED`), plus an audio clip (≤3 MB, audio MIME). Without `ENABLE_VOICE_CLONE=true` + key → `503 CLONE_UNAVAILABLE`; with it → `POST /voices/create` and `{voice_mode:"clone", clone_available:true}`. Provider quality rejection → `422 CLONE_REJECTED`. |
| `POST /call/start` | `ready` | Requires ≥1 target; zero targets → `422 NO_TARGETS`. Replay with the same `request_id` returns the stored reply. `language: "tamil"` → `422 UNSUPPORTED_LANGUAGE` unless `ENABLE_TAMIL=true`. |
| `POST /call/turn` | `in_call` | `turn_id` must equal the active turn (`409 STALE_TURN` otherwise). Terminal calls reject new turns with `409 CALL_ENDED`; replaying a processed `request_id` returns the stored response. |
| `POST /call/transcribe` | `in_call` | Validates multipart. Local mode → `503 PROVIDER_UNAVAILABLE`; live mode → Saaras v4 transcript `{transcript, language}`. Never guesses a transcript and never advances the round. |
| `PATCH /session/:id/transactions/:txn_id/classification` | `in_call`, `complete`, `ended` | Body `{classification}`. Reclassifies an included confirmed debit row (user override / disagreement with the Excuse-O-Meter) and returns `{transaction, confirmed_discretionary_paise, confirmed_impulse_paise}`. Non-debit/excluded → `422 INVALID_OVERRIDE`; unknown row → `404`. |
| `GET /autopsy/:id` | `ready`, `complete`, `ended` | `review` → `409 REVIEW_REQUIRED`; `in_call` → `409 CALL_IN_PROGRESS`. `ready` supports the zero-target neutral summary. |
| `POST /session/:id/savings` | `ready`, `complete`, `ended` | Same state errors as autopsy. |
| `POST /session/:id/translate` | `ready`, `complete`, `ended` | Body `{text, target_language}`. Translates the user's habit via Mayura when live; local mode → `503 PROVIDER_UNAVAILABLE`. Text with digits or `₹ $ %` → `422 TRANSLATION_UNSAFE` (protected numbers are never translated). |
| `DELETE /session/:id` | any live session | Wipes in-memory data and attempts provider cleanup; subsequent access is `404`. |

## Review rules (`PATCH /session/:id/review`)

- `transactions` must contain every session row exactly once (no missing, duplicate or unknown IDs).
- `amount_paise`: integer, `0 … 10_000_000_000` (₹10,00,00,000). Floats, negatives and out-of-range values are `422 INVALID_REVIEW`.
- `merchant`: trimmed, 1–80 characters.
- `timestamp`: `null` or ISO 8601 with `Z`/offset (`2026-12-18T02:14:00+05:30`). If present, `date_local` must equal the timestamp's own local date; if `date_local` is `null` it is derived from the timestamp. A missing timestamp is never guessed.
- `direction`: `debit | credit | refund | transfer | unknown`.
- `classification`: `essential | planned | discretionary | impulse | uncertain`. `impulse` is only ever set by explicit user action (review or call answer).
- `excluded`: boolean. Excluded rows never count in totals and cannot be targets.
- `target_txn_ids`: unique, at most 3, each must be an included (`excluded=false`) `debit` row. Order is the round order.
- `statement_period`: `{start, end}` with `YYYY-MM-DD` or `null`; `start ≤ end`.
- Rows whose fields changed from the parsed sample get `source.origin = "user_corrected"`; untouched rows keep `"sample"`.

## Call rules

- `POST /call/start` body: `{session_id, language, tone, request_id, hangup_enabled?}`. Supported languages: `hinglish`, `hindi`, `telugu`, `english`; `tamil` only when `ENABLE_TAMIL=true`. Anything else → `422 UNSUPPORTED_LANGUAGE`. `tone`: `gentle | playful` (changes question and feedback wording; protected facts are never altered).
- `CallReply = {round, turn_id, active_txn_id, roast_text, audio}`. `roast_text` is a deterministic localized question built only from the active confirmed row's amount, merchant and local date.
- `POST /call/turn` body: `{session_id, turn_id, request_id, text_excuse, classification, action}`.
  - `action=respond`: requires non-empty `text_excuse` (≤1000 chars after trim) and a `classification`. The user's classification is written to the active transaction and drives totals (`user_classification`). `assessment` is the illustrative Excuse-O-Meter read: Prism when live, otherwise the local typed rubric (`source: "rubric"` or `"unknown"`). A self-confirmed `impulse` increments `strikes_total`; when `hangup_enabled` is true and `strikes_total >= 2`, the call ends with `hung_up: true`.
  - `action=skip`: no classification recorded; `assessment.source = "unknown"`; advances to the next target or completes.
  - `action=end`: ends the call immediately; `next = null`; `assessment.source = "unknown"`.
  - `reply_text` is feedback only; `next` is the next question or `null` when terminal. The frontend plays/displays them in order.
- Maximum 3 rounds (or fewer when fewer targets are selected). No new turn is accepted after `complete`/`ended`.

## Autopsy and savings rules

- `confirmed_discretionary_paise` = sum of included, confirmed `debit` rows classified `discretionary` or `impulse`.
- `confirmed_impulse_paise` = sum of included, confirmed `debit` rows classified `impulse` (a subset of discretionary).
- Credits, refunds, transfers, `unknown` directions and excluded rows never count as spending. Refunds are not netted against debits.
- `worst_txn` = highest confirmed impulse (amount descending, stable ID tie-break) or `null`. It is sanitized: `{id, date_local, merchant, amount_paise, currency, classification}` — no timestamp, source row refs or raw ledger.
- `reviewed_count` = number of rows with `confirmed: true`.
- `habit_options` are localized safe suggestions, not commitments.
- Savings: `monthly = floor(B × R / 10000)`, `annual = monthly × 12`, `cap = B − monthly`, using integer arithmetic (`i128` intermediate). `B` is `0 … 100_000_000_000` paise; `R` is `0 … 10000` basis points; `habit` is 1–160 characters after trim. Worked example: `B=482000, R=4000 → 192800 / 2313600 / 289200`.

## Error envelope and codes

```json
{ "error": { "code": "UNKNOWN_SAMPLE", "message": "…", "retryable": false }, "request_id": "req_0123456789abcdef" }
```

| HTTP | Codes used |
|---|---|
| 400 | `BAD_REQUEST`, `CONSENT_REQUIRED` |
| 401 | `UNAUTHORIZED` |
| 404 | `NOT_FOUND` |
| 405 | `METHOD_NOT_ALLOWED` |
| 409 | `REVIEW_REQUIRED`, `INVALID_STATE`, `CALL_ALREADY_STARTED`, `CALL_IN_PROGRESS`, `CALL_ENDED`, `STALE_TURN`, `CONCURRENT_REQUEST`, `IDEMPOTENCY_CONFLICT` |
| 410 | `SESSION_EXPIRED` |
| 413 | `PAYLOAD_TOO_LARGE` |
| 415 | `UNSUPPORTED_MEDIA` |
| 422 | `UNKNOWN_SAMPLE`, `UNREADABLE_STATEMENT`, `INVALID_REVIEW`, `INVALID_TURN`, `UNSUPPORTED_LANGUAGE`, `NO_TARGETS`, `INVALID_SAVINGS`, `CLONE_REJECTED`, `UNREADABLE_AUDIO`, `INVALID_OVERRIDE`, `INVALID_TRANSLATION`, `TRANSLATION_UNSAFE` |
| 429 | `RATE_LIMITED`, `CAPACITY_EXCEEDED` |
| 500 | `INTERNAL` |
| 502 | `PROVIDER_BAD_RESPONSE` (live provider returned an unexpected body) |
| 503 | `PROVIDER_UNAVAILABLE`, `CLONE_UNAVAILABLE` |
| 504 | `PROVIDER_TIMEOUT` (live provider timed out) |

`502`/`504` are only emitted when a provider key is configured. Provider auth/quota failures map to
`503 PROVIDER_UNAVAILABLE` (non-retryable) without leaking provider bodies or credentials; 429 maps
to `429 RATE_LIMITED`; transient 5xx/timeouts are retried at most `PROVIDER_MAX_RETRIES` times
(default 1) before mapping. TTS and Prism failures are non-fatal: audio becomes `null` and scoring
falls back to the local rubric.

## Auth, limits and privacy

- `POST /parse-statement` returns `session_id` and a separate 256-bit `session_token` (64 hex chars). Only the SHA-256 hash is stored. Send `Authorization: Bearer <session_token>` on every session-scoped request. Cross-session tokens → `401`.
- Limits (env-configurable): JSON body 256 KB; upload 5 MB (PDF/PNG/JPG magic-byte checked); audio 3 MB; 200 transactions; 3 targets; 3 rounds; 100 concurrent sessions; 3 new sessions per IP per 10 minutes; idle expiry 60 min; absolute expiry 2 h; tombstone 10 min.
- `DELETE` wipes the session and returns `404` on subsequent access. Expired sessions return `410` until the tombstone expires, then `404`.
- No tokens, bodies, raw statements or voice data are logged. Request logs contain only `request_id`, method, route pattern, status and duration.
