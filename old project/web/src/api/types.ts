// API contract v0.2 types — mirror PRD.md Section 5 and server/src/types.rs.

export type Language = "hinglish" | "hindi" | "telugu" | "english" | "tamil";
export type Tone = "gentle" | "playful";
export type Persona = "future_you" | "ca_uncle" | "disappointed_dad";
export type Direction = "debit" | "credit" | "refund" | "transfer" | "unknown";
export type Classification = "essential" | "planned" | "discretionary" | "impulse" | "uncertain";
export type Origin = "extracted" | "sample" | "user_corrected";
export type AssumptionSource = "user_budget" | "statement_representative";
export type AssessmentSource = "prism" | "llm" | "user" | "rubric" | "unknown";

export interface TransactionSource {
  page: number | null;
  row_ref: string | null;
  origin: Origin;
}

export interface TransactionItem {
  id: string;
  timestamp: string | null;
  date_local: string | null;
  merchant: string;
  amount_paise: number;
  currency: "INR";
  direction: Direction;
  classification: Classification;
  confirmed: boolean;
  excluded: boolean;
  source: TransactionSource;
}

export interface StatementPeriod {
  start: string | null;
  end: string | null;
}

export interface AudioPayload {
  base64: string;
  mime: string;
  duration_ms: number | null;
}

export interface CallReply {
  round: number;
  turn_id: string;
  active_txn_id: string;
  roast_text: string;
  audio: AudioPayload | null;
}

export interface Assessment {
  label: Classification;
  reason: string;
  source: AssessmentSource;
  confidence: number | null;
}

export interface TurnResponse {
  user_transcript: string;
  assessment: Assessment;
  user_classification: Classification | null;
  strikes_total: number;
  call_ended: boolean;
  hung_up: boolean;
  next: CallReply | null;
  reply_text: string;
  audio: AudioPayload | null;
}

export interface SanitizedTransaction {
  id: string;
  date_local: string | null;
  merchant: string;
  amount_paise: number;
  currency: "INR";
  classification: Classification;
}

export interface AutopsyResponse {
  statement_period: StatementPeriod | null;
  confirmed_discretionary_paise: number;
  confirmed_impulse_paise: number;
  worst_txn: SanitizedTransaction | null;
  reviewed_count: number;
  habit_options: string[];
  export_audio: AudioPayload | null;
}

export interface SavingsResult {
  monthly_savings_paise: number;
  annual_savings_paise: number;
  monthly_cap_paise: number;
  assumption_source: AssumptionSource;
  habit: string;
}

export interface SampleSummary {
  id: string;
  label: string;
  description: string;
}

export interface ProviderStatus {
  vision: boolean;
  stt: boolean;
  tts: boolean;
  prism: boolean;
  mayura: boolean;
  clone: boolean;
}

export interface HealthResponse {
  status: "ok";
  version: string;
  features: string[];
  mode: "local-deterministic" | "sarvam" | string;
  providers: ProviderStatus;
  languages: Language[];
}

export interface ParseResponse {
  session_id: string;
  session_token: string;
  transactions: TransactionItem[];
  statement_period: StatementPeriod | null;
  status: "review";
  extraction_source?: "sample" | "sarvam-vision" | string;
  warnings?: string[];
}

export interface ReviewTransactionPayload {
  id: string;
  amount_paise: number;
  merchant: string;
  timestamp: string | null;
  date_local: string | null;
  direction: Direction;
  classification: Classification;
  excluded: boolean;
}

export interface ReviewRequest {
  transactions: ReviewTransactionPayload[];
  target_txn_ids: string[];
  statement_period: StatementPeriod | null;
}

export interface ReviewResponse {
  transactions: TransactionItem[];
  target_txn_ids: string[];
  status: "ready";
}

export interface VoiceResponse {
  voice_mode: "preset" | "clone";
  persona: Persona;
  clone_available: boolean;
}

export interface CallStartRequest {
  session_id: string;
  language: Language;
  tone: Tone;
  request_id: string;
  hangup_enabled?: boolean;
}

export interface OverrideClassificationResponse {
  transaction: TransactionItem;
  confirmed_discretionary_paise: number;
  confirmed_impulse_paise: number;
}

export interface TranslateResponse {
  translated_text: string;
  target_language: Language;
  provider: string;
}

export interface CallTurnRequest {
  session_id: string;
  turn_id: string;
  request_id: string;
  text_excuse: string | null;
  classification: Classification | null;
  action: "respond" | "skip" | "end";
}

export interface TranscribeResponse {
  transcript: string;
  language: string;
}

export interface SavingsRequest {
  monthly_discretionary_paise: number;
  reduction_bps: number;
  assumption_source: AssumptionSource;
  habit: string;
}

export interface DeleteResponse {
  deleted: true;
  provider_cleanup: "deleted" | "pending" | "not_applicable" | "failed";
}

export interface ErrorEnvelope {
  error: {
    code: string;
    message: string;
    retryable: boolean;
  };
  request_id: string;
}
