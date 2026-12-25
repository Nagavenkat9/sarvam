// F12 — client-side preview of the same deterministic savings arithmetic the
// server performs. Used for live slider feedback; the server response remains
// authoritative when the plan is saved.

export interface SavingsPreview {
  monthlySavingsPaise: number;
  annualSavingsPaise: number;
  monthlyCapPaise: number;
  twelveMonthKeepPaise: number;
  twelveMonthChangePaise: number;
}

export function computeSavingsPreview(baselinePaise: number, reductionBps: number): SavingsPreview {
  if (!Number.isSafeInteger(baselinePaise) || baselinePaise < 0) {
    throw new RangeError("baselinePaise must be a nonnegative safe integer");
  }
  if (!Number.isSafeInteger(reductionBps) || reductionBps < 0 || reductionBps > 10000) {
    throw new RangeError("reductionBps must be an integer between 0 and 10000");
  }
  const b = BigInt(baselinePaise);
  const r = BigInt(reductionBps);
  const monthly = (b * r) / 10000n; // floor for nonnegative integers
  const annual = monthly * 12n;
  const cap = b - monthly;
  return {
    monthlySavingsPaise: Number(monthly),
    annualSavingsPaise: Number(annual),
    monthlyCapPaise: Number(cap),
    twelveMonthKeepPaise: Number(b * 12n),
    twelveMonthChangePaise: Number((b - monthly) * 12n),
  };
}
