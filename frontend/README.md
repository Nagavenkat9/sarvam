# BrokeYou — 2027 edition (frontend, pre-integration)

Cumulative frontend update. Extract into the existing `sarvam/frontend` folder; preserve package.json, package-lock.json, tsconfigs and existing main.tsx. No backend files or Sarvam credentials. Run `npm run build`, `npm run lint`, then `npm run dev`.

## Real local functionality
Sample transaction selection/correction, consent-gated local recordings, synthetic ringtone, scripted three-round conversation, local-only browser voice playback when available, self-classification, deterministic savings scenario, redacted PNG receipt and text habit export. Recordings are discarded on leaving the relevant component. Upload validates name/type/size only; no document extraction. Preferences are previews, not actual multilingual/clone/tone synthesis. No real AI assessment or audio clip export yet. No live calls or credit consumption.

## Integration handoff
Agree on one PRD and contracts before coding the network adapter. The v0.2 PRD proposes `/api/v1` health, samples, parse-statement, review, voice, call/start, call/transcribe, call/turn, autopsy, savings, delete. Original repository PRD uses different routes/fields. This release intentionally uses local UI types and does not guess which contract your teammate implemented. Map integer paise, nullable audio, session bearer token, reviewed target IDs, turn/request IDs, errors and deletion explicitly. Confirm provider access, consent/retention/deletion and rate limits; keep provider keys backend-only. No silent fallback from live to mock. For voice export, use only verified redacted preset-voice audio supplied by backend. Test live in stages: health (no provider call), sample start + TTS, text turn, STT, real upload, multilingual, Prism, clone if approved. Track actual usage and preserve demo credits.

## Verification
Check responsive layout at 360/390/768/1440px, keyboard focus, two samples, edit/exclude/confirm, decline/answer, ringtone mute, microphone denial and cleanup, local speech fallback, skip/end, results after zero and three answers, absent/zero/positive budget, PNG download, promise download, restart. Example ₹5,000 at 40% gives ₹2,000 monthly, ₹24,000 annually, ₹3,000 cap. Do not commit generated dist, node_modules, private env files, bank statements or recordings.
