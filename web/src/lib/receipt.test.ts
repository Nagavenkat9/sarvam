import { describe, expect, it } from "vitest";
import type { AutopsyResponse, SavingsResult } from "../api/types";
import {
  buildReceiptModel,
  layoutReceipt,
  zigzagClipPath,
  type MeasureText,
  type SavedPlanState,
} from "./receipt";

const autopsy: AutopsyResponse = {
  statement_period: { start: "2026-11-26", end: "2026-12-25" },
  confirmed_discretionary_paise: 275600,
  confirmed_impulse_paise: 145700,
  worst_txn: {
    id: "txn_17",
    date_local: "2026-12-18",
    merchant: "Blinkit Commerce",
    amount_paise: 84200,
    currency: "INR",
    classification: "impulse",
  },
  reviewed_count: 22,
  habit_options: ["Set a weekly cap for food delivery"],
  export_audio: null,
};

const savedResult: SavingsResult = {
  monthly_savings_paise: 192800,
  annual_savings_paise: 2313600,
  monthly_cap_paise: 289200,
  assumption_source: "statement_representative",
  habit: "Limit late-night delivery to twice a month",
};

const savedPlan: SavedPlanState = {
  result: savedResult,
  baselinePaise: 482000,
  reductionPct: 40,
};

const measure: MeasureText = (text) => text.length * 12;

describe("receipt model", () => {
  it("builds a redacted model with no exact timestamps or session identifiers", () => {
    const model = buildReceiptModel({
      autopsy,
      habit: "Limit late-night delivery to twice a month",
      savedPlan: null,
      receiptNo: "BY-2027-TEST",
    });
    expect(model.discretionaryValue).toBe("₹2,756");
    expect(model.impulseValue).toBe("₹1,457");
    expect(model.worstLines).toEqual(["Blinkit Commerce", "18 Dec 2026 · ₹842"]);
    expect(model.periodValue).toBe("26 Nov 2026 – 25 Dec 2026");
    expect(model.reviewedValue).toBe("22 transactions");
    expect(model.plan).toBeNull();
    const raw = JSON.stringify(model);
    expect(raw).not.toContain("02:14");
    expect(raw).not.toContain("2026-12-18T");
    expect(raw).not.toContain("sess_");
    expect(raw).not.toContain("txn_17");
    expect(raw).not.toContain("token");
  });

  it("says nothing to roast when there is no confirmed impulse", () => {
    const model = buildReceiptModel({
      autopsy: { ...autopsy, worst_txn: null, confirmed_impulse_paise: 0 },
      habit: "",
      savedPlan: null,
      receiptNo: "BY-2027-NONE",
    });
    expect(model.worstLines).toEqual(["None confirmed — nothing to roast."]);
    expect(model.habitValue).toBe("Not chosen yet");
  });

  it("includes the saved plan with explicit assumptions", () => {
    const model = buildReceiptModel({
      autopsy,
      habit: savedResult.habit,
      savedPlan,
      receiptNo: "BY-2027-PLAN",
    });
    expect(model.plan).not.toBeNull();
    expect(model.plan?.baselineAmount).toBe("₹4,820");
    expect(model.plan?.reductionPct).toBe(40);
    expect(model.plan?.monthlyAmount).toBe("₹1,928");
    expect(model.plan?.annualAmount).toBe("₹23,136");
    expect(model.plan?.capAmount).toBe("₹2,892");
    expect(model.plan?.assumptionLabel).toContain("representative of a typical month");
  });

  it("lays out text ops without leaking forbidden data", () => {
    const model = buildReceiptModel({
      autopsy,
      habit: savedResult.habit,
      savedPlan,
      receiptNo: "BY-2027-PLAN",
    });
    const { ops, height } = layoutReceipt(model, measure, 900);
    const text = ops
      .filter((op): op is Extract<(typeof ops)[number], { kind: "text" }> => op.kind === "text")
      .map((op) => op.text)
      .join("\n");
    expect(text).toContain("BROKEYOU");
    expect(text).toContain("2027 FINANCIAL AUTOPSY");
    expect(text).toContain("₹2,756");
    expect(text).toContain("₹1,457");
    expect(text).toContain("Blinkit Commerce");
    expect(text).toContain("18 Dec 2026 · ₹842");
    expect(text).toContain("₹23,136");
    expect(text).toContain("RECEIPT NO. BY-2027-PLAN");
    expect(text).not.toContain("02:14");
    expect(text).not.toContain("sess_");
    expect(text).not.toContain("txn_17");
    expect(height).toBeGreaterThan(900);
  });

  it("generates a closed zigzag clip path", () => {
    const path = zigzagClipPath(4, 10);
    expect(path.startsWith("polygon(")).toBe(true);
    expect(path.endsWith(")")).toBe(true);
    expect(path).toContain("0.000% 10px");
    expect(path).toContain("100.000% 10px");
    expect(path).toContain("calc(100% - 10px)");
  });
});
