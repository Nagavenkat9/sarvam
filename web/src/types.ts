import type {
  CallReply,
  Language,
  Persona,
  StatementPeriod,
  Tone,
  TransactionItem,
} from "./api/types";

export interface SessionBase {
  sessionId: string;
  token: string;
  transactions: TransactionItem[];
  statementPeriod: StatementPeriod | null;
  targets: string[];
  language: Language;
  tone: Tone;
  persona: Persona;
  voiceMode: "preset" | "clone";
  hangupEnabled: boolean;
}

export interface ActiveCallSession extends SessionBase {
  initialReply: CallReply;
}
