import type {
  AutopsyResponse,
  CallReply,
  CallStartRequest,
  CallTurnRequest,
  Classification,
  DeleteResponse,
  ErrorEnvelope,
  HealthResponse,
  Language,
  OverrideClassificationResponse,
  ParseResponse,
  Persona,
  ReviewRequest,
  ReviewResponse,
  SampleSummary,
  SavingsRequest,
  SavingsResult,
  TranscribeResponse,
  TranslateResponse,
  TurnResponse,
  VoiceResponse,
} from "./types";
import { ApiError } from "./errors";
import { createMockApi } from "./mock";

export { ApiError } from "./errors";

// Default to 127.0.0.1 (not "localhost") so local dev never depends on how a
// machine resolves localhost between IPv4 and IPv6.
export const API_BASE = (
  (import.meta.env.VITE_API_BASE_URL as string | undefined) ?? "http://127.0.0.1:8080/api/v1"
).replace(/\/+$/, "");

export const USE_MOCK = (import.meta.env.VITE_USE_MOCK as string | undefined) === "true";

export interface Api {
  getHealth(): Promise<HealthResponse>;
  getSamples(): Promise<{ samples: SampleSummary[] }>;
  parseSample(sampleId: string): Promise<ParseResponse>;
  parseUpload(file: File): Promise<ParseResponse>;
  review(sessionId: string, token: string, payload: ReviewRequest): Promise<ReviewResponse>;
  setVoice(sessionId: string, token: string, persona: Persona): Promise<VoiceResponse>;
  cloneVoice(
    sessionId: string,
    token: string,
    audio: Blob,
    consentVersion: string,
  ): Promise<VoiceResponse>;
  startCall(token: string, payload: CallStartRequest): Promise<CallReply>;
  transcribe(token: string, sessionId: string, audio: Blob): Promise<TranscribeResponse>;
  turn(token: string, payload: CallTurnRequest): Promise<TurnResponse>;
  overrideClassification(
    sessionId: string,
    token: string,
    txnId: string,
    classification: Classification,
  ): Promise<OverrideClassificationResponse>;
  getAutopsy(sessionId: string, token: string): Promise<AutopsyResponse>;
  saveSavings(sessionId: string, token: string, payload: SavingsRequest): Promise<SavingsResult>;
  translateHabit(
    sessionId: string,
    token: string,
    text: string,
    targetLanguage: Language,
  ): Promise<TranslateResponse>;
  deleteSession(sessionId: string, token: string): Promise<DeleteResponse>;
}

interface RequestOptions {
  method?: string;
  token?: string;
  body?: unknown;
  form?: FormData;
}

async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
  const headers: Record<string, string> = {};
  if (opts.token) headers.Authorization = `Bearer ${opts.token}`;
  let body: BodyInit | undefined;
  if (opts.form) {
    body = opts.form;
  } else if (opts.body !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(opts.body);
  }

  let res: Response;
  try {
    res = await fetch(`${API_BASE}${path}`, {
      method: opts.method ?? "GET",
      headers,
      body,
    });
  } catch {
    throw new ApiError(
      0,
      "NETWORK_ERROR",
      "Could not reach the server. Check that the API is running and try again.",
      true,
      null,
    );
  }

  const text = await res.text();
  let json: unknown = null;
  try {
    json = text ? (JSON.parse(text) as unknown) : null;
  } catch {
    json = null;
  }

  if (!res.ok) {
    const envelope = json as Partial<ErrorEnvelope> | null;
    const err = envelope?.error;
    throw new ApiError(
      res.status,
      err?.code ?? "HTTP_ERROR",
      err?.message ?? `Request failed (${res.status}).`,
      err?.retryable ?? res.status >= 500,
      envelope?.request_id ?? null,
    );
  }
  return json as T;
}

const liveApi: Api = {
  getHealth: () => request<HealthResponse>("/health"),
  getSamples: () => request<{ samples: SampleSummary[] }>("/samples"),
  parseSample: (sampleId) =>
    request<ParseResponse>("/parse-statement", {
      method: "POST",
      body: { sample_id: sampleId },
    }),
  parseUpload: (file) => {
    const form = new FormData();
    form.append("file", file);
    return request<ParseResponse>("/parse-statement", { method: "POST", form });
  },
  review: (sessionId, token, payload) =>
    request<ReviewResponse>(`/session/${encodeURIComponent(sessionId)}/review`, {
      method: "PATCH",
      token,
      body: payload,
    }),
  setVoice: (sessionId, token, persona) =>
    request<VoiceResponse>(`/session/${encodeURIComponent(sessionId)}/voice`, {
      method: "POST",
      token,
      body: { persona },
    }),
  cloneVoice: (sessionId, token, audio, consentVersion) => {
    const form = new FormData();
    form.append("audio", audio, "voice.webm");
    form.append("consent_confirmed", "true");
    form.append("consent_version", consentVersion);
    form.append("adult_self_attested", "true");
    return request<VoiceResponse>(`/session/${encodeURIComponent(sessionId)}/voice`, {
      method: "POST",
      token,
      form,
    });
  },
  startCall: (token, payload) =>
    request<CallReply>("/call/start", { method: "POST", token, body: payload }),
  transcribe: (token, sessionId, audio) => {
    const form = new FormData();
    form.append("session_id", sessionId);
    form.append("audio", audio, "answer.webm");
    return request<TranscribeResponse>("/call/transcribe", { method: "POST", token, form });
  },
  turn: (token, payload) =>
    request<TurnResponse>("/call/turn", { method: "POST", token, body: payload }),
  overrideClassification: (sessionId, token, txnId, classification) =>
    request<OverrideClassificationResponse>(
      `/session/${encodeURIComponent(sessionId)}/transactions/${encodeURIComponent(txnId)}/classification`,
      { method: "PATCH", token, body: { classification } },
    ),
  getAutopsy: (sessionId, token) =>
    request<AutopsyResponse>(`/autopsy/${encodeURIComponent(sessionId)}`, { token }),
  saveSavings: (sessionId, token, payload) =>
    request<SavingsResult>(`/session/${encodeURIComponent(sessionId)}/savings`, {
      method: "POST",
      token,
      body: payload,
    }),
  translateHabit: (sessionId, token, text, targetLanguage) =>
    request<TranslateResponse>(`/session/${encodeURIComponent(sessionId)}/translate`, {
      method: "POST",
      token,
      body: { text, target_language: targetLanguage },
    }),
  deleteSession: (sessionId, token) =>
    request<DeleteResponse>(`/session/${encodeURIComponent(sessionId)}`, {
      method: "DELETE",
      token,
    }),
};

export const api: Api = USE_MOCK ? createMockApi() : liveApi;

export function newRequestId(): string {
  if (typeof crypto !== "undefined" && typeof crypto.randomUUID === "function") {
    return crypto.randomUUID();
  }
  return `req-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

export function errorMessage(err: unknown): string {
  if (err instanceof ApiError) return err.message;
  if (err instanceof Error) return err.message;
  return "Something went wrong. Please try again.";
}
