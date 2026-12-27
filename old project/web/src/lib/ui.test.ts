import { describe, expect, it } from "vitest";
import type { Language } from "../api/types";
import { t, uiDict, uiKeys } from "./ui";

const LANGS: Language[] = ["english", "hinglish", "hindi", "telugu", "tamil"];

function placeholders(value: string): string[] {
  return [...value.matchAll(/\{(\w+)\}/g)].map((m) => m[1]!).sort();
}

describe("UI localization (F06)", () => {
  it("has every key in every advertised language", () => {
    const keys = uiKeys();
    expect(keys.length).toBeGreaterThan(100);
    for (const lang of LANGS) {
      const dict = uiDict(lang);
      for (const key of keys) {
        expect(dict[key], `${lang}.${key}`).toBeTruthy();
        expect(dict[key].trim().length, `${lang}.${key}`).toBeGreaterThan(0);
      }
    }
  });

  it("preserves every placeholder in every translation", () => {
    const en = uiDict("english");
    for (const lang of LANGS) {
      const dict = uiDict(lang);
      for (const key of uiKeys()) {
        expect(placeholders(dict[key]), `${lang}.${key}`).toEqual(placeholders(en[key]));
      }
    }
  });

  it("interpolates variables and keeps protected values intact", () => {
    expect(t("english", "call_round", { n: 1, m: 3 })).toBe("Round 1 of 3");
    expect(t("hindi", "call_round", { n: 2, m: 3 })).toContain("2");
    expect(t("telugu", "selected_label", { n: 3, amount: "₹3,341" })).toContain("₹3,341");
    expect(t("tamil", "call_round", { n: 1, m: 2 })).toContain("1");
    expect(t("hinglish", "cta_start")).toBe("Expect Call From 2027");
    expect(t("english", "meter_confidence", { pct: 82 })).toBe("confidence 82%");
  });

  it("uses distinct translations for the release languages", () => {
    const en = uiDict("english");
    const hi = uiDict("hindi");
    const te = uiDict("telugu");
    const ta = uiDict("tamil");
    expect(hi.review_confirmed).not.toBe(en.review_confirmed);
    expect(te.review_confirmed).not.toBe(en.review_confirmed);
    expect(ta.review_confirmed).not.toBe(en.review_confirmed);
    expect(hi.meter_title).toContain("Excuse-O-Meter");
    expect(ta.autopsy_title).toContain("2027");
  });
});
