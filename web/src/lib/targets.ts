import type { TransactionItem } from "../api/types";

/** Rows eligible to be discussed: included debit transactions only. */
export function eligibleTargets(transactions: TransactionItem[]): TransactionItem[] {
  return transactions.filter((t) => t.direction === "debit" && !t.excluded);
}

/**
 * Suggested candidates: highest confirmed debit amount first, stable ID
 * tie-break (PRD Section 6.3). No time-of-day or merchant-only inference.
 */
export function suggestTargets(transactions: TransactionItem[], max = 3): string[] {
  return eligibleTargets(transactions)
    .slice()
    .sort((a, b) => b.amount_paise - a.amount_paise || a.id.localeCompare(b.id))
    .slice(0, max)
    .map((t) => t.id);
}

export function isEligibleTarget(t: Pick<TransactionItem, "direction" | "excluded">): boolean {
  return t.direction === "debit" && !t.excluded;
}
