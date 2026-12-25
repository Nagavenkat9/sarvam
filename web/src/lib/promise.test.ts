import { describe, expect, it } from "vitest";
import type { SavingsResult } from "../api/types";
import { buildCommitmentText, buildPromiseLine, makeReceiptNo } from "./promise";

const savedPlan: SavingsResult = {
  monthly_savings_paise: 192800,
  annual_savings_paise: 2313600,
  monthly_cap_paise: 289200,
  assumption_source: "user_budget",
  habit: "Save on payday",
};

describe("future-self promise", () => {
  it("builds a supportive localized line", () => {
    expect(buildPromiseLine("english", "Save on payday")).toContain("Future You is rooting for you");
    expect(buildPromiseLine("hinglish", "Save on payday")).toContain("Future You aapke saath hai");
    expect(buildPromiseLine("hindi", "Save on payday")).toContain("Future You आपके साथ है");
    expect(buildPromiseLine("telugu", "Save on payday")).toContain("Future You మీ వెంటే ఉంది");
  });

  it("builds a commitment download with plan details and no private identifiers", () => {
    const text = buildCommitmentText({
      habit: "Save on payday",
      promiseLine: buildPromiseLine("english", "Save on payday"),
      savedPlan,
      receiptNo: "BY-2027-TEST",
    });
    expect(text).toContain("MY FUTURE-SELF PROMISE");
    expect(text).toContain("Promise: Save on payday");
    expect(text).toContain("Monthly baseline: ₹4,820");
    expect(text).toContain("Monthly saving: ₹1,928");
    expect(text).toContain("12-month potential saving: ₹23,136");
    expect(text).toContain("New monthly cap: ₹2,892");
    expect(text).toContain("Not a prediction, guaranteed outcome or investment advice.");
    expect(text).not.toContain("sess_");
    expect(text).not.toContain("token");
  });

  it("omits the plan block when no plan is saved", () => {
    const text = buildCommitmentText({
      habit: "Wait 10 minutes",
      promiseLine: buildPromiseLine("english", "Wait 10 minutes"),
      savedPlan: null,
      receiptNo: "BY-2027-TEST",
    });
    expect(text).not.toContain("REWRITE YOUR 2027");
    expect(text).toContain("Promise: Wait 10 minutes");
  });

  it("generates a receipt number in the expected format", () => {
    expect(makeReceiptNo()).toMatch(/^BY-2027-[A-Z2-9]{4}$/);
  });
});
