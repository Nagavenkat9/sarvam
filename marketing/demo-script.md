# 45–60 second demo script (synthetic data only)

**Setup before recording:** Rust API running (`cd server && cargo run`), web running
(`cd web && npm run dev`), browser at 1280×800 or a phone-sized window, fresh tab.
In local mode (no `SARVAM_API_KEY`) the call is captions-only; with a key, audio plays.

| Time | Visual | Voiceover / action |
|---|---|---|
| 0–6s | Setup hero + two sample cards | "Your future self is calling — answer before your wallet regrets it. This is BrokeYou, a fictional call from December 2027." |
| 6–12s | Click **2 AM Hostel UPI** | "Pick a synthetic statement. Every row starts uncertain — nothing is called waste before I confirm it." |
| 12–22s | Review screen: edit `txn_17` to `1000`, merchant `Blinkit`, classification `Impulse`; confirm review | "I can fix anything the statement got wrong. That correction flows straight into the call and the final totals." |
| 22–30s | Call setup → **Expect Call From 2027** → incoming call → Answer | "Hinglish, Hindi, Telugu or English. Gentle or playful tone. Preset voices — cloning is consent-gated and off by default." |
| 30–42s | Round 1 question, type answer, pick classification, send; show Excuse-O-Meter + next question | "Future You asks about one reviewed transaction at a time — grounded in the exact amount, merchant and date. The Excuse-O-Meter gives an illustrative read; my own classification drives the totals, and I can disagree and change it." |
| 42–50s | End call → **Open your 2027 autopsy** | "The receipt shows confirmed discretionary and impulse totals, the highest confirmed impulse — or nothing to roast if there isn't one." |
| 50–58s | Rewrite Your 2027: pick baseline, 50% cut, show two futures, save plan | "Two futures: keep this habit, or change it. Exact paise arithmetic, explicit assumptions, no investment returns." |
| 58–60s | **Download receipt PNG** preview → confirm | "Redacted by default. Preview, confirm, download. Nothing is published automatically." |

**Optional extra beats:** enable **Dramatic hang-up** in setup and confirm two impulses to show
the playful dropped-call screen; switch the header language to हिंदी / తెలుగు to show localized
labels; upload a PDF with a key configured to show Sarvam Vision extraction.

**Honesty notes to say aloud if asked:** without a provider key this build runs in local
deterministic mode — no live Sarvam call is made, audio is captions-only, uploads and cloning
return explicit unavailable errors, and the optional browser demo voice is not Sarvam audio.
With a key, Document AI Extract, Saaras v4, Bulbul v4 Flash, Prism and Mayura are called using
the endpoints recorded in `docs/provider-capabilities.md`; no live smoke test has been run in
this build.
