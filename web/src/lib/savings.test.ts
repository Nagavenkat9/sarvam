import { describe, expect, it } from "vitest";
import { computeSavingsPreview } from "./savings";

describe("F12 savings preview parity with the server", () => {
  it("matches the PRD worked example B=482000, R=4000", () => {
    const p = computeSavingsPreview(482000, 4000);
    expect(p.monthlySavingsPaise).toBe(192800); // ₹1,928
    expect(p.annualSavingsPaise).toBe(2313600); // ₹23,136
    expect(p.monthlyCapPaise).toBe(289200); // ₹2,892
    expect(p.twelveMonthKeepPaise).toBe(5784000);
    expect(p.twelveMonthChangePaise).toBe(5784000 - 2313600);
  });

  it("handles 0%, 100%, floor rounding and large baselines exactly", () => {
    expect(computeSavingsPreview(482000, 0)).toEqual({
      monthlySavingsPaise: 0,
      annualSavingsPaise: 0,
      monthlyCapPaise: 482000,
      twelveMonthKeepPaise: 5784000,
      twelveMonthChangePaise: 5784000,
    });
    const full = computeSavingsPreview(482000, 10000);
    expect(full.monthlySavingsPaise).toBe(482000);
    expect(full.annualSavingsPaise).toBe(5784000);
    expect(full.monthlyCapPaise).toBe(0);
    expect(full.twelveMonthChangePaise).toBe(0);

    const floor = computeSavingsPreview(999, 3333);
    expect(floor.monthlySavingsPaise).toBe(332);
    expect(floor.annualSavingsPaise).toBe(3984);
    expect(floor.monthlyCapPaise).toBe(667);

    const big = computeSavingsPreview(100_000_000_000, 10000);
    expect(big.monthlySavingsPaise).toBe(100_000_000_000);
    expect(big.annualSavingsPaise).toBe(1_200_000_000_000);
    expect(big.monthlyCapPaise).toBe(0);
  });

  it("rejects invalid inputs", () => {
    expect(() => computeSavingsPreview(-1, 100)).toThrow(RangeError);
    expect(() => computeSavingsPreview(100.5, 100)).toThrow(RangeError);
    expect(() => computeSavingsPreview(1000, -1)).toThrow(RangeError);
    expect(() => computeSavingsPreview(1000, 10001)).toThrow(RangeError);
    expect(() => computeSavingsPreview(1000, 40.5)).toThrow(RangeError);
  });
});
