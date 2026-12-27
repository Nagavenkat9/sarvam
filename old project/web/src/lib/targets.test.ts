import { describe, expect, it } from "vitest";
import type { TransactionItem } from "../api/types";
import { eligibleTargets, isEligibleTarget, suggestTargets } from "./targets";

function txn(
  id: string,
  amount_paise: number,
  direction: TransactionItem["direction"] = "debit",
  excluded = false,
): TransactionItem {
  return {
    id,
    timestamp: null,
    date_local: "2026-12-18",
    merchant: `Merchant ${id}`,
    amount_paise,
    currency: "INR",
    direction,
    classification: "uncertain",
    confirmed: true,
    excluded,
    source: { page: 1, row_ref: "r1", origin: "sample" },
  };
}

describe("target suggestions", () => {
  it("ranks eligible debits by amount descending with stable ID tie-break", () => {
    const txns = [
      txn("txn_03", 50000),
      txn("txn_01", 90000),
      txn("txn_02", 90000),
      txn("txn_04", 120000, "credit"),
      txn("txn_05", 200000, "debit", true),
      txn("txn_06", 70000),
    ];
    expect(suggestTargets(txns)).toEqual(["txn_01", "txn_02", "txn_06"]);
  });

  it("returns at most three suggestions and handles fewer eligible rows", () => {
    const many = Array.from({ length: 8 }, (_, i) => txn(`txn_${i}`, (i + 1) * 1000));
    expect(suggestTargets(many)).toHaveLength(3);
    expect(suggestTargets(many)).toEqual(["txn_7", "txn_6", "txn_5"]);
    expect(suggestTargets([txn("a", 100, "refund"), txn("b", 200, "transfer")])).toEqual([]);
  });

  it("treats only included debits as eligible", () => {
    expect(isEligibleTarget({ direction: "debit", excluded: false })).toBe(true);
    expect(isEligibleTarget({ direction: "debit", excluded: true })).toBe(false);
    expect(isEligibleTarget({ direction: "credit", excluded: false })).toBe(false);
    expect(isEligibleTarget({ direction: "refund", excluded: false })).toBe(false);
    expect(isEligibleTarget({ direction: "transfer", excluded: false })).toBe(false);
    expect(eligibleTargets([txn("a", 1, "debit"), txn("b", 2, "credit")]).map((t) => t.id)).toEqual([
      "a",
    ]);
  });
});
