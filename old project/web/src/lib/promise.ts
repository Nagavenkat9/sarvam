import type { Language, SavingsResult } from "../api/types";
import { formatPaise } from "./format";

/** Short supportive closing line for the future-self promise. */
export function buildPromiseLine(language: Language, habit: string): string {
  const h = habit.trim();
  switch (language) {
    case "hinglish":
      return `Promise note ho gaya: “${h}”. Future You aapke saath hai.`;
    case "hindi":
      return `वादा नोट हो गया: “${h}”. Future You आपके साथ है।`;
    case "telugu":
      return `వాగ్దానం నమోదైంది: “${h}”. Future You మీ వెంటే ఉంది.`;
    default:
      return `Promise noted: “${h}”. Future You is rooting for you.`;
  }
}

export interface CommitmentInput {
  habit: string;
  promiseLine: string;
  savedPlan: SavingsResult | null;
  receiptNo: string;
}

/** Local commitment text download. Contains no session ID, token or raw ledger. */
export function buildCommitmentText(input: CommitmentInput): string {
  const lines: string[] = [
    "CALL FROM BROKE YOU (2027) — MY FUTURE-SELF PROMISE",
    "Fictional experience · illustrative arithmetic only",
    "",
    `Promise: ${input.habit.trim()}`,
    input.promiseLine,
    "",
  ];
  if (input.savedPlan) {
    const p = input.savedPlan;
    const baseline = p.monthly_cap_paise + p.monthly_savings_paise;
    lines.push("REWRITE YOUR 2027 (saved plan)");
    lines.push(`Monthly baseline: ${formatPaise(baseline)}`);
    lines.push(`Monthly saving: ${formatPaise(p.monthly_savings_paise)}`);
    lines.push(`12-month potential saving: ${formatPaise(p.annual_savings_paise)}`);
    lines.push(`New monthly cap: ${formatPaise(p.monthly_cap_paise)}`);
    lines.push(
      p.assumption_source === "statement_representative"
        ? "Assumption: the reviewed statement period is representative of a typical month."
        : "Assumption: monthly discretionary budget entered by you.",
    );
    lines.push("");
  }
  lines.push("Not a prediction, guaranteed outcome or investment advice. No investment returns assumed.");
  lines.push(`Receipt no: ${input.receiptNo}`);
  return `${lines.join("\n")}\n`;
}

export function makeReceiptNo(): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let code = "";
  for (let i = 0; i < 4; i++) {
    code += alphabet[Math.floor(Math.random() * alphabet.length)];
  }
  return `BY-2027-${code}`;
}
