import { describe, expect, it } from "vitest";
import {
  formatDateShort,
  formatDuration,
  formatPaise,
  formatPeriod,
  formatTimeLocal,
  groupIndian,
  isValidDateString,
  paiseToRupeeInput,
  parseRupeesToPaise,
} from "./format";

describe("Indian money formatting", () => {
  it("groups digits in the Indian numbering system", () => {
    expect(groupIndian("842")).toBe("842");
    expect(groupIndian("1299")).toBe("1,299");
    expect(groupIndian("15000")).toBe("15,000");
    expect(groupIndian("100000")).toBe("1,00,000");
    expect(groupIndian("10000000")).toBe("1,00,00,000");
    expect(groupIndian("0")).toBe("0");
  });

  it("formats paise as rupees with decimals only when needed", () => {
    expect(formatPaise(84200)).toBe("₹842");
    expect(formatPaise(129900)).toBe("₹1,299");
    expect(formatPaise(1500000)).toBe("₹15,000");
    expect(formatPaise(84250)).toBe("₹842.50");
    expect(formatPaise(5)).toBe("₹0.05");
    expect(formatPaise(0)).toBe("₹0");
  });

  it("parses rupee inputs to integer paise and rejects invalid values", () => {
    expect(parseRupeesToPaise("842")).toBe(84200);
    expect(parseRupeesToPaise("1,299.50")).toBe(129950);
    expect(parseRupeesToPaise("₹ 0.05")).toBe(5);
    expect(parseRupeesToPaise("0")).toBe(0);
    expect(parseRupeesToPaise("")).toBeNull();
    expect(parseRupeesToPaise("12.345")).toBeNull();
    expect(parseRupeesToPaise("-5")).toBeNull();
    expect(parseRupeesToPaise("abc")).toBeNull();
    expect(parseRupeesToPaise("1000000000")).toBeNull(); // above ₹10,00,00,000
  });

  it("round-trips paise to rupee input strings", () => {
    expect(paiseToRupeeInput(84200)).toBe("842");
    expect(paiseToRupeeInput(84250)).toBe("842.50");
    expect(paiseToRupeeInput(5)).toBe("0.05");
  });
});

describe("date and duration formatting", () => {
  it("formats local dates and periods", () => {
    expect(formatDateShort("2026-12-18")).toBe("18 Dec 2026");
    expect(formatDateShort(null)).toBe("—");
    expect(formatDateShort("2026-13-40")).toBe("—");
    expect(formatPeriod({ start: "2026-11-26", end: "2026-12-25" })).toBe(
      "26 Nov 2026 – 25 Dec 2026",
    );
    expect(formatPeriod(null)).toBe("Period not set");
    expect(formatPeriod({ start: null, end: null })).toBe("Period not set");
  });

  it("extracts local wall-clock time from offset-aware timestamps", () => {
    expect(formatTimeLocal("2026-12-18T02:14:00+05:30")).toBe("02:14");
    expect(formatTimeLocal(null)).toBeNull();
  });

  it("formats durations and validates calendar dates", () => {
    expect(formatDuration(0)).toBe("0:00");
    expect(formatDuration(65)).toBe("1:05");
    expect(isValidDateString("2026-12-18")).toBe(true);
    expect(isValidDateString("2026-02-29")).toBe(false);
    expect(isValidDateString("2024-02-29")).toBe(true);
    expect(isValidDateString("18-12-2026")).toBe(false);
  });
});
