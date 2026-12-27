// Explicit development-only mock (VITE_USE_MOCK=true). Mirrors the v0.2
// contract in local-deterministic mode so the UI can run without the Rust
// server. Never used when the live API is reachable.

import hostelRaw from "../../../samples/hostel_late_night.json";
import weekendRaw from "../../../samples/weekend_impulse.json";
import { formatPaise } from "../lib/format";
import { computeSavingsPreview } from "../lib/savings";
import type { Api } from "./client";
import { ApiError } from "./errors";
import type {
  Assessment,
  AutopsyResponse,
  CallReply,
  Classification,
  Language,
  Persona,
  SampleSummary,
  SavingsResult,
  StatementPeriod,
  Tone,
  TransactionItem,
  TurnResponse,
} from "./types";

interface SampleDataset {
  id: string;
  label: string;
  description: string;
  statement_period: StatementPeriod;
  transactions: TransactionItem[];
}

const SAMPLES = [hostelRaw, weekendRaw] as unknown as SampleDataset[];

interface MockSession {
  id: string;
  token: string;
  status: "review" | "ready" | "in_call" | "complete" | "ended";
  transactions: TransactionItem[];
  statementPeriod: StatementPeriod | null;
  targets: string[];
  language: Language | null;
  tone: Tone | null;
  persona: Persona;
  hangupEnabled: boolean;
  round: number;
  activeTxnId: string | null;
  turnId: string | null;
  strikes: number;
  idempotency: Map<string, { kind: string; fingerprint: string; response: unknown }>;
  savings: SavingsResult | null;
}

const MONTHS_EN = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const MONTHS_HI = ["जनवरी", "फ़रवरी", "मार्च", "अप्रैल", "मई", "जून", "जुलाई", "अगस्त", "सितंबर", "अक्टूबर", "नवंबर", "दिसंबर"];
const MONTHS_TE = ["జనవరి", "ఫిబ్రవరి", "మార్చి", "ఏప్రిల్", "మే", "జూన్", "జులై", "ఆగస్టు", "సెప్టెంబర్", "అక్టోబర్", "నవంబర్", "డిసెంబర్"];
const MONTHS_TA = ["ஜனவரி", "பிப்ரவரி", "மார்ச்", "ஏப்ரல்", "மே", "ஜூன்", "ஜூலை", "ஆகஸ்ட்", "செப்டம்பர்", "அக்டோபர்", "நவம்பர்", "டிசம்பர்"];

function fail(status: number, code: string, message: string, retryable = false): never {
  throw new ApiError(status, code, message, retryable, "req_mock");
}

function clone<T>(value: T): T {
  return JSON.parse(JSON.stringify(value)) as T;
}

function newId(prefix: string): string {
  return `${prefix}_${Math.random().toString(16).slice(2, 12)}${Date.now().toString(16).slice(-6)}`;
}

function dateLabel(dateLocal: string | null, lang: Language): string | null {
  if (!dateLocal) return null;
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateLocal);
  if (!m) return null;
  const month = Number(m[2]);
  const day = Number(m[3]);
  const months =
    lang === "hindi" ? MONTHS_HI : lang === "telugu" ? MONTHS_TE : lang === "tamil" ? MONTHS_TA : MONTHS_EN;
  return `${day} ${months[month - 1]}`;
}

function question(lang: Language, tone: Tone, txn: TransactionItem): string {
  const amount = formatPaise(txn.amount_paise);
  const merchant = txn.merchant;
  const date = dateLabel(txn.date_local, lang);
  const gentle = tone === "gentle";
  switch (lang) {
    case "hinglish":
      return date
        ? `${amount}, ${merchant} par, ${date} ko. ${gentle ? "Koi judgement nahi — " : ""}Yeh planned purchase tha ya impulse?`
        : `${amount}, ${merchant} par (date statement mein nahi hai). ${gentle ? "Koi judgement nahi — " : ""}Yeh planned purchase tha ya impulse?`;
    case "hindi":
      return date
        ? `${amount}, ${merchant} पर, ${date} को। ${gentle ? "कोई जजमेंट नहीं — " : ""}क्या वह planned purchase था या impulse?`
        : `${amount}, ${merchant} पर (तारीख़ स्टेटमेंट में नहीं है)। ${gentle ? "कोई जजमेंट नहीं — " : ""}क्या वह planned purchase था या impulse?`;
    case "telugu":
      return date
        ? `${amount}, ${merchant} వద్ద, ${date}న. ${gentle ? "ఎలాంటి తీర్పూ లేదు — " : ""}అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?`
        : `${amount}, ${merchant} వద్ద (తేదీ స్టేట్‌మెంట్‌లో లేదు). ${gentle ? "ఎలాంటి తీర్పూ లేదు — " : ""}అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?`;
    case "tamil":
      return date
        ? `${amount}, ${merchant} இல், ${date} அன்று. ${gentle ? "எந்தத் தீர்ப்பும் இல்லை — " : ""}அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?`
        : `${amount}, ${merchant} இல் (தேதி அறிக்கையில் இல்லை). ${gentle ? "எந்தத் தீர்ப்பும் இல்லை — " : ""}அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?`;
    default:
      return date
        ? `${amount} at ${merchant} on ${date}. ${gentle ? "No judgement here — " : ""}Was that a planned purchase or an impulse?`
        : `${amount} at ${merchant} (date not shown on the statement). ${gentle ? "No judgement here — " : ""}Was that a planned purchase or an impulse?`;
  }
}

function feedback(lang: Language, tone: Tone, c: Classification): string {
  const gentle = tone === "gentle";
  const packs: Record<Language, Record<Classification, string>> = {
    english: {
      essential: gentle
        ? "Essential spending is valid. No strikes for this one — let's keep it out of the cuts."
        : "Essential? Fair enough — Future You respects a necessary purchase. No strikes.",
      planned: gentle
        ? "Planned is fine. Intentional spending is not the problem."
        : "Planned and paid for? Look at you being organised. No strikes.",
      discretionary: "Discretionary, noted. Not a crime — just worth watching.",
      impulse: gentle
        ? "You called it an impulse. Thank you for being honest — let's turn it into a plan."
        : "You called it an impulse. That's the honest answer — now let's turn it into a plan.",
      uncertain: "Uncertain is a valid answer. We won't count it against you.",
    },
    hinglish: {
      essential: gentle
        ? "Essential spending bilkul valid hai. Is par koi strike nahi — isse cuts mein nahi rakhenge."
        : "Essential? Sahi hai — Future You ko zaroori kharch se koi problem nahi. Koi strike nahi.",
      planned: gentle
        ? "Planned hai toh theek hai. Soch-samajh kar kharch karna problem nahi hai."
        : "Planned aur paid? Wah, aap toh organised nikle. Koi strike nahi.",
      discretionary: "Discretionary, noted. Koi crime nahi — bas dhyan dene layak hai.",
      impulse: gentle
        ? "Aapne isse impulse kaha. Honest jawab ke liye shukriya — chaliye isse ek plan banate hain."
        : "Aapne isse impulse kaha. Yeh honest jawab hai — ab isse ek plan banate hain.",
      uncertain: "Uncertain bhi ek valid jawab hai. Hum isse aapke against nahi ginenge.",
    },
    hindi: {
      essential: gentle
        ? "ज़रूरी खर्च बिल्कुल जायज़ है। इस पर कोई स्ट्राइक नहीं — इसे कटौती में नहीं रखेंगे।"
        : "ज़रूरी खर्च? बिल्कुल ठीक — Future You को ज़रूरी खर्च से कोई दिक्कत नहीं। कोई स्ट्राइक नहीं।",
      planned: gentle
        ? "प्लान किया हुआ खर्च ठीक है। सोच-समझकर खर्च करना समस्या नहीं है।"
        : "प्लान किया और भुगतान किया? वाह, आप तो organised निकले। कोई स्ट्राइक नहीं।",
      discretionary: "विवेकाधीन खर्च, नोट किया। कोई अपराध नहीं — बस ध्यान देने लायक है।",
      impulse: gentle
        ? "आपने इसे इंपल्स कहा। ईमानदारी के लिए धन्यवाद — अब इसे एक प्लान में बदलते हैं।"
        : "आपने इसे इंपल्स कहा। यह ईमानदार जवाब है — अब इसे एक प्लान में बदलते हैं।",
      uncertain: "अनिश्चित भी एक वैध जवाब है। हम इसे आपके खिलाफ़ नहीं गिनेंगे।",
    },
    telugu: {
      essential: gentle
        ? "అవసరమైన ఖర్చు సరైనదే. దీనికి స్ట్రైక్ లేదు — దీన్ని తగ్గింపుల్లో చేర్చము."
        : "అవసరమా? సరే — Future You కి అవసరమైన ఖర్చుతో సమస్య లేదు. స్ట్రైక్ లేదు.",
      planned: gentle
        ? "ప్లాన్ చేసిన ఖర్చు సరే. ఆలోచించి ఖర్చు చేయడం సమస్య కాదు."
        : "ప్లాన్ చేసి చెల్లించారా? మీరు organised అని తెలిసింది. స్ట్రైక్ లేదు.",
      discretionary: "ఇష్టారాజ్య ఖర్చు, నోట్ చేశాను. నేరం కాదు — కొంచెం గమనించదగ్గది.",
      impulse: gentle
        ? "మీరు దీన్ని ఇంపల్స్ అన్నారు. నిజాయితీకి ధన్యవాదాలు — ఇప్పుడు దీన్ని ఒక ప్లాన్‌గా మారుద్దాం."
        : "మీరు దీన్ని ఇంపల్స్ అన్నారు. ఇది నిజాయితీ జవాబు — ఇప్పుడు దీన్ని ఒక ప్లాన్‌గా మారుద్దాం.",
      uncertain: "అనిశ్చితం కూడా సరైన జవాబే. దాన్ని మీకు వ్యతిరేకంగా లెక్కించము.",
    },
    tamil: {
      essential: gentle
        ? "அத்தியாவசிய செலவு நியாயமானது. இதற்கு ஸ்ட்ரைக் இல்லை — இதைக் குறைப்பில் சேர்க்க மாட்டோம்."
        : "அத்தியாவசியமா? சரி — Future You க்கு அவசியமான வாங்குதலில் பிரச்சினை இல்லை. ஸ்ட்ரைக் இல்லை.",
      planned: gentle
        ? "திட்டமிட்ட செலவு பரவாயில்லை. யோசித்துச் செலவழிப்பது பிரச்சினை இல்லை."
        : "திட்டமிட்டு பணம் செலுத்தியதா? நீங்கள் ஒழுங்காக இருக்கிறீர்கள். ஸ்ட்ரைக் இல்லை.",
      discretionary: "விருப்பத்தேர்வு செலவு, குறித்துக்கொண்டேன். குற்றம் இல்லை — கவனிக்க வேண்டியது மட்டுமே.",
      impulse: gentle
        ? "இதை உணர்ச்சிவசப்பட்ட வாங்குதல் என்று சொன்னீர்கள். நேர்மைக்கு நன்றி — இப்போது அதை ஒரு திட்டமாக மாற்றுவோம்."
        : "இதை உணர்ச்சிவசப்பட்ட வாங்குதல் என்று சொன்னீர்கள். அதுவே நேர்மையான பதில் — இப்போது அதை ஒரு திட்டமாக மாற்றுவோம்.",
      uncertain: "உறுதியில்லை என்பதும் சரியான பதிலே. அதை உங்களுக்கு எதிராக எண்ண மாட்டோம்.",
    },
  };
  return packs[lang][c];
}

const HABITS: Record<Language, string[]> = {
  english: [
    "Set a weekly cap for food delivery",
    "Wait 10 minutes before any late-night order",
    "Move a fixed amount to savings on payday",
    "Cancel one unused subscription this month",
  ],
  hinglish: [
    "Food delivery ke liye weekly cap set karein",
    "Late-night order se pehle 10 minute rukein",
    "Payday par fixed amount savings mein daalein",
    "Is mahine ek unused subscription cancel karein",
  ],
  hindi: [
    "फ़ूड डिलीवरी के लिए साप्ताहिक सीमा तय करें",
    "लेट-नाइट ऑर्डर से पहले 10 मिनट रुकें",
    "पेडे पर तय रकम बचत में डालें",
    "इस महीने एक अनुपयोगी सब्सक्रिप्शन बंद करें",
  ],
  telugu: [
    "ఫుడ్ డెలివరీకి వారానికి పరిమితి పెట్టండి",
    "లేట్-నైట్ ఆర్డర్ ముందు 10 నిమిషాలు ఆగండి",
    "పేడే రోజు ఒక నిర్దిష్ట మొత్తం పొదుపులో వేయండి",
    "ఈ నెలలో వాడని ఒక సబ్‌స్క్రిప్షన్ రద్దు చేయండి",
  ],
  tamil: [
    "உணவு டெலிவரிக்கு வாராந்திர வரம்பு வையுங்கள்",
    "இரவு நேர ஆர்டருக்கு முன் 10 நிமிடம் காத்திருங்கள்",
    "சம்பள நாளில் ஒரு நிலையான தொகையை சேமிப்பில் போடுங்கள்",
    "இந்த மாதம் பயன்படுத்தாத ஒரு சந்தாவை ரத்து செய்யுங்கள்",
  ],
};

const RUBRIC: Array<[Classification, string[]]> = [
  ["essential", ["medicine", "medicines", "pharmacy", "hospital", "rent", "electricity", "groceries", "mess", "dawa", "dawai", "zaroori", "दवा", "दवाई", "ज़रूरी", "मందు", "అవసరం"]],
  ["planned", ["planned", "plan", "budget", "saved up", "decided", "pehle se", "plan kiya", "पहले से", "प्लान किया", "ప్లాన్"]],
  ["discretionary", ["wanted", "treat", "fun", "shopping", "movie", "coffee", "snacks", "maza", "शौक", "మజా"]],
  ["impulse", ["impulse", "craving", "couldn't resist", "didn't plan", "unplanned", "late night", "2 am", "bina soche", "achanak", "mann kiya", "अचानक", "बिना सोचे", "హఠాత్తుగా", "திடீர்"]],
];

function rubric(text: string): { label: Classification; matched: boolean } {
  const lower = text.toLowerCase();
  let best: Classification = "uncertain";
  let bestScore = 0;
  let tie = false;
  for (const [label, words] of RUBRIC) {
    const score = words.filter((w) => lower.includes(w)).length;
    if (score > bestScore) {
      best = label;
      bestScore = score;
      tie = false;
    } else if (score === bestScore && score > 0) {
      tie = true;
    }
  }
  if (bestScore === 0 || tie) return { label: "uncertain", matched: false };
  return { label: best, matched: true };
}

function totals(s: MockSession): { discretionary: number; impulse: number } {
  const debits = s.transactions.filter((t) => t.confirmed && !t.excluded && t.direction === "debit");
  const disc = debits.filter((t) => t.classification === "discretionary" || t.classification === "impulse");
  const impulse = debits.filter((t) => t.classification === "impulse");
  return {
    discretionary: disc.reduce((sum, t) => sum + t.amount_paise, 0),
    impulse: impulse.reduce((sum, t) => sum + t.amount_paise, 0),
  };
}

export function createMockApi(): Api {
  const sessions = new Map<string, MockSession>();

  function auth(sessionId: string, token: string): MockSession {
    const s = sessions.get(sessionId);
    if (!s) fail(404, "NOT_FOUND", "Session not found.");
    if (s.token !== token) fail(401, "UNAUTHORIZED", "Missing or invalid session token.");
    return s;
  }

  function replyFor(s: MockSession, txn: TransactionItem): CallReply {
    return {
      round: s.round,
      turn_id: s.turnId!,
      active_txn_id: txn.id,
      roast_text: question(s.language ?? "english", s.tone ?? "playful", txn),
      audio: null,
    };
  }

  return {
    async getHealth() {
      return {
        status: "ok",
        version: "0.2.0",
        features: ["F01", "F02", "F03", "F04", "F05", "F06", "F07", "F11", "F12", "F13", "F14", "F15", "F17"],
        mode: "local-deterministic",
        providers: { vision: false, stt: false, tts: false, prism: false, mayura: false, clone: false },
        languages: ["hinglish", "hindi", "telugu", "english"],
      };
    },
    async getSamples() {
      const samples: SampleSummary[] = SAMPLES.map((s) => ({ id: s.id, label: s.label, description: s.description }));
      return { samples };
    },
    async parseSample(sampleId) {
      const sample = SAMPLES.find((s) => s.id === sampleId);
      if (!sample) fail(422, "UNKNOWN_SAMPLE", "Unknown sample_id. Use GET /api/v1/samples to list synthetic samples.");
      const id = newId("sess");
      const token = newId("tok") + newId("tok");
      const session: MockSession = {
        id,
        token,
        status: "review",
        transactions: clone(sample.transactions),
        statementPeriod: clone(sample.statement_period),
        targets: [],
        language: null,
        tone: null,
        persona: "future_you",
        hangupEnabled: false,
        round: 0,
        activeTxnId: null,
        turnId: null,
        strikes: 0,
        idempotency: new Map(),
        savings: null,
      };
      sessions.set(id, session);
      return {
        session_id: id,
        session_token: token,
        transactions: clone(session.transactions),
        statement_period: clone(session.statementPeriod),
        status: "review",
        extraction_source: "sample",
        warnings: [],
      };
    },
    async parseUpload() {
      fail(503, "PROVIDER_UNAVAILABLE", "Document extraction is not available in this local build. Use a synthetic sample to continue.", true);
    },
    async review(sessionId, token, payload) {
      const s = auth(sessionId, token);
      if (s.status !== "review" && s.status !== "ready") fail(409, "INVALID_STATE", "Transactions can only be reviewed before the call starts.");
      if (payload.transactions.length !== s.transactions.length) fail(422, "INVALID_REVIEW", "Review must include every transaction in the session exactly once.");
      const byId = new Map(payload.transactions.map((t) => [t.id, t]));
      if (byId.size !== s.transactions.length) fail(422, "INVALID_REVIEW", "Duplicate or unknown transaction ids.");
      for (const target of payload.target_txn_ids) {
        const row = byId.get(target);
        if (!row) fail(422, "INVALID_REVIEW", `Unknown target transaction id: ${target}`);
        if (row.excluded) fail(422, "INVALID_REVIEW", "Excluded transactions cannot be selected for discussion.");
        if (row.direction !== "debit") fail(422, "INVALID_REVIEW", "Only debit transactions can be selected for discussion.");
      }
      if (payload.target_txn_ids.length > 3) fail(422, "INVALID_REVIEW", "Select at most three transactions to discuss.");
      s.transactions = s.transactions.map((orig) => {
        const row = byId.get(orig.id);
        if (!row) fail(422, "INVALID_REVIEW", "Review must include every transaction in the session exactly once.");
        const changed =
          row.amount_paise !== orig.amount_paise ||
          row.merchant !== orig.merchant ||
          row.timestamp !== orig.timestamp ||
          row.date_local !== orig.date_local ||
          row.direction !== orig.direction ||
          row.classification !== orig.classification ||
          row.excluded !== orig.excluded;
        return {
          ...orig,
          timestamp: row.timestamp,
          date_local: row.date_local,
          merchant: row.merchant,
          amount_paise: row.amount_paise,
          direction: row.direction,
          classification: row.classification,
          confirmed: true,
          excluded: row.excluded,
          source: { ...orig.source, origin: changed ? "user_corrected" : orig.source.origin },
        };
      });
      s.targets = [...payload.target_txn_ids];
      s.statementPeriod = payload.statement_period;
      s.status = "ready";
      return { transactions: clone(s.transactions), target_txn_ids: [...s.targets], status: "ready" };
    },
    async setVoice(sessionId, token, persona) {
      const s = auth(sessionId, token);
      if (s.status !== "review" && s.status !== "ready") fail(409, "INVALID_STATE", "Voice can only be changed before the call starts.");
      s.persona = persona;
      return { voice_mode: "preset", persona, clone_available: false };
    },
    async cloneVoice() {
      fail(503, "CLONE_UNAVAILABLE", "Voice cloning is not enabled in this build. Preset voices remain available.");
    },
    async startCall(token, payload) {
      const s = auth(payload.session_id, token);
      if (!["hinglish", "hindi", "telugu", "english"].includes(payload.language)) {
        fail(422, "UNSUPPORTED_LANGUAGE", "Language is not enabled in this release. Supported: hinglish, hindi, telugu, english.");
      }
      const hangupEnabled = payload.hangup_enabled ?? false;
      const fingerprint = JSON.stringify({ language: payload.language, tone: payload.tone, hangupEnabled });
      const existing = s.idempotency.get(payload.request_id);
      if (existing) {
        if (existing.kind === "start" && existing.fingerprint === fingerprint) return clone(existing.response as CallReply);
        fail(409, "IDEMPOTENCY_CONFLICT", "request_id was already used with a different request.");
      }
      if (s.status === "review") fail(409, "REVIEW_REQUIRED", "Confirm the transaction review before starting the call.");
      if (s.status === "in_call") fail(409, "CALL_ALREADY_STARTED", "This call has already started.");
      if (s.status !== "ready") fail(409, "CALL_ENDED", "This call has already ended. Open the summary instead.");
      if (s.targets.length === 0) fail(422, "NO_TARGETS", "No transactions were selected to discuss. Select at least one transaction or view the neutral summary.");
      s.language = payload.language;
      s.tone = payload.tone;
      s.hangupEnabled = hangupEnabled;
      s.status = "in_call";
      s.round = 1;
      s.activeTxnId = s.targets[0]!;
      s.turnId = newId("turn");
      s.strikes = 0;
      const txn = s.transactions.find((t) => t.id === s.activeTxnId)!;
      const reply = replyFor(s, txn);
      s.idempotency.set(payload.request_id, { kind: "start", fingerprint, response: clone(reply) });
      return reply;
    },
    async transcribe() {
      fail(503, "PROVIDER_UNAVAILABLE", "Speech recognition is not available in this local build. Type your answer instead.", true);
    },
    async turn(token, payload) {
      const s = auth(payload.session_id, token);
      const text = (payload.text_excuse ?? "").trim();
      const classification = payload.classification ?? null;
      const fingerprint = JSON.stringify({ turn_id: payload.turn_id, action: payload.action, text_excuse: text, classification });
      const existing = s.idempotency.get(payload.request_id);
      if (existing) {
        if (existing.kind === "turn" && existing.fingerprint === fingerprint) return clone(existing.response as TurnResponse);
        fail(409, "IDEMPOTENCY_CONFLICT", "request_id was already used with a different request.");
      }
      if (s.status === "review") fail(409, "REVIEW_REQUIRED", "Confirm the transaction review before starting the call.");
      if (s.status === "ready") fail(409, "INVALID_STATE", "The call has not started yet.");
      if (s.status !== "in_call") fail(409, "CALL_ENDED", "This call has ended. Open the summary instead.");
      if (s.turnId !== payload.turn_id) fail(409, "STALE_TURN", "This question is no longer active. Reload the current question.");
      const lang = s.language ?? "english";
      const tone = s.tone ?? "playful";
      const active = s.transactions.find((t) => t.id === s.activeTxnId)!;
      let assessment: Assessment;
      let replyText: string;
      let userClassification: Classification | null = null;
      let callEnded = false;
      let hungUp = false;
      let next: CallReply | null = null;
      if (payload.action === "respond") {
        if (!text) fail(422, "INVALID_TURN", "text_excuse is required when action is respond.");
        if (!classification) fail(422, "INVALID_TURN", "classification is required when action is respond.");
        userClassification = classification;
        if (active.classification !== classification) {
          active.classification = classification;
          active.source.origin = "user_corrected";
        }
        const r = rubric(text);
        assessment = r.matched
          ? {
              label: r.label,
              reason: `Illustrative read from the local rubric: the words you used sound ${r.label}. Your own classification still drives the totals.`,
              source: "rubric",
              confidence: null,
            }
          : {
              label: "uncertain",
              reason: "No clear signal in the wording — treated as uncertain. Your own classification still drives the totals.",
              source: "unknown",
              confidence: null,
            };
        replyText = feedback(lang, tone, classification);
        if (classification === "impulse") {
          s.strikes += 1;
          if (s.hangupEnabled && s.strikes >= 2) {
            hungUp = true;
            callEnded = true;
            s.status = "ended";
            s.turnId = null;
            s.activeTxnId = null;
            replyText = `${replyText} Two confirmed impulses — Future You is dramatically hanging up. Your summary is still yours to rewrite.`;
          }
        }
      } else if (payload.action === "skip") {
        assessment = { label: "uncertain", reason: "Skipped — no classification recorded.", source: "unknown", confidence: null };
        replyText = "Skipped. No classification recorded for this one.";
      } else {
        assessment = { label: "uncertain", reason: "Call ended by you — no classification recorded.", source: "unknown", confidence: null };
        replyText = "Call ended. Your summary is ready whenever you are.";
      }
      if (payload.action === "end") {
        s.status = "ended";
        s.turnId = null;
        s.activeTxnId = null;
        callEnded = true;
      } else if (!callEnded) {
        if (s.round < s.targets.length) {
          s.round += 1;
          s.activeTxnId = s.targets[s.round - 1]!;
          s.turnId = newId("turn");
          next = replyFor(s, s.transactions.find((t) => t.id === s.activeTxnId)!);
        } else {
          s.status = "complete";
          s.turnId = null;
          s.activeTxnId = null;
          callEnded = true;
          replyText = `${replyText} That's all. Let's look at your 2027 summary.`;
        }
      }
      const response: TurnResponse = {
        user_transcript: payload.action === "respond" ? text : "",
        assessment,
        user_classification: userClassification,
        strikes_total: s.strikes,
        call_ended: callEnded,
        hung_up: hungUp,
        next,
        reply_text: replyText,
        audio: null,
      };
      s.idempotency.set(payload.request_id, { kind: "turn", fingerprint, response: clone(response) });
      return response;
    },
    async overrideClassification(sessionId, token, txnId, classification) {
      const s = auth(sessionId, token);
      if (s.status !== "in_call" && s.status !== "complete" && s.status !== "ended") {
        fail(409, "INVALID_STATE", "Classifications can only be changed during or after the call.");
      }
      const txn = s.transactions.find((t) => t.id === txnId);
      if (!txn) fail(404, "NOT_FOUND", "Transaction not found.");
      if (!txn.confirmed || txn.excluded || txn.direction !== "debit") {
        fail(422, "INVALID_OVERRIDE", "Only included confirmed debit transactions can be reclassified.");
      }
      if (txn.classification !== classification) {
        txn.classification = classification;
        txn.source.origin = "user_corrected";
      }
      const t = totals(s);
      return {
        transaction: clone(txn),
        confirmed_discretionary_paise: t.discretionary,
        confirmed_impulse_paise: t.impulse,
      };
    },
    async getAutopsy(sessionId, token) {
      const s = auth(sessionId, token);
      if (s.status === "review") fail(409, "REVIEW_REQUIRED", "Confirm the transaction review first.");
      if (s.status === "in_call") fail(409, "CALL_IN_PROGRESS", "Finish or end the call before opening the summary.");
      const debits = s.transactions.filter((t) => t.confirmed && !t.excluded && t.direction === "debit");
      const disc = debits.filter((t) => t.classification === "discretionary" || t.classification === "impulse");
      const impulse = debits.filter((t) => t.classification === "impulse");
      const worst = impulse.slice().sort((a, b) => b.amount_paise - a.amount_paise || a.id.localeCompare(b.id))[0] ?? null;
      const autopsy: AutopsyResponse = {
        statement_period: clone(s.statementPeriod),
        confirmed_discretionary_paise: disc.reduce((sum, t) => sum + t.amount_paise, 0),
        confirmed_impulse_paise: impulse.reduce((sum, t) => sum + t.amount_paise, 0),
        worst_txn: worst
          ? {
              id: worst.id,
              date_local: worst.date_local,
              merchant: worst.merchant,
              amount_paise: worst.amount_paise,
              currency: "INR",
              classification: worst.classification,
            }
          : null,
        reviewed_count: s.transactions.filter((t) => t.confirmed).length,
        habit_options: [...HABITS[s.language ?? "english"]],
        export_audio: null,
      };
      return autopsy;
    },
    async saveSavings(sessionId, token, payload) {
      const s = auth(sessionId, token);
      if (s.status === "review") fail(409, "REVIEW_REQUIRED", "Confirm the transaction review first.");
      if (s.status === "in_call") fail(409, "CALL_IN_PROGRESS", "Finish or end the call before saving a plan.");
      if (!Number.isInteger(payload.monthly_discretionary_paise) || payload.monthly_discretionary_paise < 0) {
        fail(422, "INVALID_SAVINGS", "monthly_discretionary_paise out of range.");
      }
      if (!Number.isInteger(payload.reduction_bps) || payload.reduction_bps < 0 || payload.reduction_bps > 10000) {
        fail(422, "INVALID_SAVINGS", "reduction_bps must be between 0 and 10000.");
      }
      const habit = payload.habit.trim();
      if (!habit || habit.length > 160) fail(422, "INVALID_SAVINGS", "habit must be 1-160 characters.");
      const preview = computeSavingsPreview(payload.monthly_discretionary_paise, payload.reduction_bps);
      const result: SavingsResult = {
        monthly_savings_paise: preview.monthlySavingsPaise,
        annual_savings_paise: preview.annualSavingsPaise,
        monthly_cap_paise: preview.monthlyCapPaise,
        assumption_source: payload.assumption_source,
        habit,
      };
      s.savings = result;
      return clone(result);
    },
    async translateHabit() {
      fail(503, "PROVIDER_UNAVAILABLE", "Translation is not available in this local build. Your habit stays in your own words.", true);
    },
    async deleteSession(sessionId, token) {
      auth(sessionId, token);
      sessions.delete(sessionId);
      return { deleted: true, provider_cleanup: "not_applicable" };
    },
  };
}
