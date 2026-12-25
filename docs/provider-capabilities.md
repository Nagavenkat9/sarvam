# Provider capabilities and verification status

**Status date:** 25 December 2026 · **Build:** v0.2.2 (local deterministic mode by default; Sarvam adapters enabled when `SARVAM_API_KEY` is set)

PRD Section 3 requires that, before coding each adapter, the team records the official
endpoint, model identifier, payload, response, audio formats, language support, quota,
deletion/retention terms and a successful smoke test. It also forbids guessing provider
routes. This file records what was read from the official documentation and what is
still unverified.

## What is true in this build

| Check | Result |
|---|---|
| `SARVAM_API_KEY` present in the build environment | **No** — no key was provided to this build. |
| Live provider smoke test performed | **No** — no request reached `api.sarvam.ai`. |
| Endpoints / model IDs read from official docs (https://docs.sarvam.ai/, 25 Dec 2026) | **Yes** — recorded in the table below. |
| Provider routes guessed or coded from memory | **No** — every route below comes from the docs pages listed. |
| Adapter behaviour tested | **Yes, against a local mock server** (`server/tests/common/mock.rs`, `server/tests/features.rs`): request paths, `api-subscription-key` header, payload fields, polling, retries, error mapping, fallbacks. |
| Provider retention / deletion terms verified | **No** — therefore voice cloning is OFF unless `ENABLE_VOICE_CLONE=true` is set explicitly, and Document AI uploads are reported as `provider_cleanup: "pending"`. |
| Live audio / extraction / scoring in this build | **No** — `mode: "local-deterministic"`, `audio`/`export_audio` are `null`, uploads return `503 PROVIDER_UNAVAILABLE`. |

The earlier 403 authentication failure noted in the PRD remains unresolved until a key
and a verified smoke test exist. This build does not claim any live Sarvam integration.

## Recorded provider contract (from docs, not live-tested)

| Capability | Endpoint & model | Auth | Notes from docs |
|---|---|---|---|
| Document extraction (F02) | `POST /doc-ai/v1/job/extract` (multipart: `file`, `schema` JSON string, `language`, `output_format=json`, `mode=basic`, `instructions`; optional `Idempotency-Key`); poll `GET /doc-ai/v1/job/{job_id}/status`; fetch `GET /doc-ai/v1/job/{job_id}/results` → `{result, annotations, usage}`. Default model `sarvam-vision-v1`. | `api-subscription-key` (bad key → **401**) | Async job; terminal statuses `completed`, `partially_completed`, `failed`, `rejected`. Formats: PDF, JPEG, PNG, TIFF, DOCX, ZIP. No documented delete endpoint for jobs/uploads. |
| Speech to text (F04) | `POST /speech-to-text` (multipart: `file`, `model=saaras:v4`, `mode=transcribe|codemix|…`, optional `language_code`, optional `keyterms` JSON array ≤50 terms) → `{request_id, transcript, language_code, language_probability}`. | `api-subscription-key` (bad key → **403**) | REST max 30 s per request; WebM/WAV/MP3/OGG/M4A etc. |
| Text to speech (F04, F07) | `POST /text-to-speech` (JSON: `text`, `language_code`, `model=bulbul:v4-flash`, `speaker`, `pace`, `pitch`, `speech_sample_rate`, `output_audio_codec=wav`, `enable_preprocessing`) → `{request_id, audios:[base64]}`. | `api-subscription-key` (bad key → **403**) | Max 2,500 chars; 11 language codes (`hi-IN`, `en-IN`, `te-IN`, `ta-IN`, …). Persona IDs used: `shubh_enhi_ads`, `shubh_hi_customer`, `shubh_hi_ecomm`, `simran_en_customer`, `shubh_en_recovery`, `rohan_en_recovery`, `kavitha_te_conversation`, `tarun_te_narration`, `gokul_ta_narration`, `vijay_ta_narration` (from the official voice catalog / v3→v4 mapping table). |
| Excuse-O-Meter scoring (F05) | `POST /v2/systemone` (JSON: `model=sarvam-prism`, `state`, `questions.classification = {type:"choice", instructions, criteria:{essential, planned, discretionary, impulse, uncertain}}`) → `answers.classification.{choice, confidence, probabilities}`. | `api-subscription-key` (bad key → **403**) | Decisions API returns probabilities only; 60 s per request; 32,768 tokens per question. |
| Instant Voice Cloning (F03) | `POST /voices/create` (multipart: `file`, `name`, `language`, `remove_background_noise`) → `{status, data:{voice_id, status, reference_text}}`; `POST /voices/clone` (multipart: `voice_id`, `text`, `language_code`) → `{audio_b64, request_id}`; `DELETE /voices/delete/{voice_id}`. | `api-subscription-key` (bad key → **401**) | Beta. Clip 5 s minimum, 10–15 s recommended, 50 MB max; 1,000 chars per generation; quality failures return `422 VALIDATION_FAILED`. |
| Translation (F06 helper) | `POST /translate` (JSON: `input`, `source_language_code=auto`, `target_language_code`, `model=mayura:v1`, `mode=modern-colloquial|code-mixed`) → `{translated_text}`. | `api-subscription-key` (bad key → **403**) | Max 1,000 chars; 10 Indian languages + English. Only used for the user's habit text, and refused when the text contains digits or currency symbols. |

Docs pages read on 25 Dec 2026: `api/developer-tools/build-with-ai`, `api-reference/authentication`,
`api/api-guides-tutorials/speech-to-text/{overview,rest-api}`, `api/api-guides-tutorials/text-to-speech/{overview,rest-api,voices,best-practices}`,
`api/api-guides-tutorials/voice-cloning/overview`, `api-reference/voice-cloning/create-voice`,
`doc-ai/getting-started/{overview,quickstart-api}`, `doc-ai/extract/overview`, `api-reference/doc-ai/job/extract`,
`api/token-factory/decisions-api`, `api/api-guides-tutorials/text-processing/overview`, `api/getting-started/errors-troubleshooting`.

## How the adapters behave when a key is configured

`SARVAM_API_KEY` switches `GET /health` to `mode: "sarvam"` and `providers` flags to `true`.
Every capability has a documented fallback so a provider failure never breaks the call:

| Capability | Live behaviour | On failure / fallback |
|---|---|---|
| Document extraction | Upload → Extract job → poll → map rows to unconfirmed `extracted` transactions (UPI IDs / long digit runs masked; times read as IST +05:30 and disclosed). | 401/403/402/5xx → `503 PROVIDER_UNAVAILABLE`; timeout → `504 PROVIDER_TIMEOUT`; 429 → `429 RATE_LIMITED`; bad JSON → `502 PROVIDER_BAD_RESPONSE`; empty/unreadable/failed job → `422 UNREADABLE_STATEMENT`. |
| Speech to text | Hold-to-talk upload → Saaras v4 (`codemix` for Hinglish, `transcribe` + language code otherwise; active merchant as keyterm) → editable transcript. | 503/504/502/429 mapped; UI tells the user to type instead. |
| Text to speech | Call questions/feedback and the ≤15 s export clip are synthesized with Bulbul v4 Flash (preset persona; cloned voice only when clone mode is active; export always preset). | Any failure → `audio: null` (captions only); export clip omitted if >15 s or no confirmed impulse. |
| Prism scoring | Excuse-O-Meter uses Prism `choice`; confidence < 0.35 is shown as uncertain. | Any failure/timeout → local typed rubric (`source: "rubric"` or `"unknown"`); no fake score. |
| Voice cloning | Only when `ENABLE_VOICE_CLONE=true` **and** a key is present: consent + adult self-attestation + clip → `POST /voices/create`; voice ID stays server-side; deleted on preset switch, session delete and expiry. | 422 quality failure → `422 CLONE_REJECTED`; 401/403/5xx → `503`; delete failure reported as `provider_cleanup: "failed"`. |
| Translation | Habit text without digits/currency → Mayura → suggested translation the user can accept. | Failure → message; habit stays in the user's words. |

**Retention caveats that remain unverified:** Document AI job/upload deletion is not documented, so
`DELETE /session/:id` reports `provider_cleanup: "pending"` after an upload; the UI warns users to
upload only redacted or synthetic files. Voice cloning stays disabled by default until the operator
verifies consent, entitlement and deletion behaviour with a real key.

## Gate to enable a live capability

1. Obtain a working `SARVAM_API_KEY`; confirm a minimal authenticated call succeeds and record the result without the secret.
2. Re-read the official docs and update the table above if any endpoint, model ID, payload, quota or retention term changed.
3. Run the live smoke tests for each capability (upload, STT, TTS, Prism, clone create/delete, translate) and record measured latency, errors and credit consumption in a private ledger.
4. Verify provider retention/deletion terms; only then set `ENABLE_VOICE_CLONE=true` and allow real (non-redacted) uploads.
5. Run the full E2E suite against the live key and update the PRD changelog.

Until then, the product runs honestly in **local deterministic mode** and labels itself as
such in the UI and in `GET /api/v1/health`.
