// Redacted thermal-receipt model + deterministic canvas renderer.
// The receipt never includes exact timestamps, session IDs, tokens, UPI IDs,
// account numbers or raw ledger lines.

import type { AutopsyResponse, SavingsResult } from "../api/types";
import { formatDateShort, formatPaise, formatPeriod } from "./format";

export interface SavedPlanState {
  result: SavingsResult;
  baselinePaise: number;
  reductionPct: number;
}

export interface ReceiptPlan {
  baselineLabel: string;
  baselineAmount: string;
  reductionLabel: string;
  reductionPct: number;
  monthlyLabel: string;
  monthlyAmount: string;
  annualLabel: string;
  annualAmount: string;
  capLabel: string;
  capAmount: string;
  assumptionLabel: string;
}

export interface ReceiptModel {
  brand: string;
  title: string;
  fictionalLabel: string;
  periodLabel: string;
  periodValue: string;
  discretionaryLabel: string;
  discretionaryValue: string;
  impulseLabel: string;
  impulseValue: string;
  worstLabel: string;
  worstLines: string[];
  reviewedLabel: string;
  reviewedValue: string;
  habitLabel: string;
  habitValue: string;
  plan: ReceiptPlan | null;
  footerLines: string[];
  receiptNo: string;
}

export interface ReceiptInput {
  autopsy: AutopsyResponse;
  habit: string;
  savedPlan: SavedPlanState | null;
  receiptNo: string;
}

export function buildReceiptModel(input: ReceiptInput): ReceiptModel {
  const { autopsy, savedPlan, receiptNo } = input;
  const habit = input.habit.trim();

  const worstLines = autopsy.worst_txn
    ? [
        autopsy.worst_txn.merchant,
        `${formatDateShort(autopsy.worst_txn.date_local)} · ${formatPaise(autopsy.worst_txn.amount_paise)}`,
      ]
    : ["None confirmed — nothing to roast."];

  const plan: ReceiptPlan | null = savedPlan
    ? {
        baselineLabel: "BASELINE (MONTHLY)",
        baselineAmount: formatPaise(savedPlan.baselinePaise),
        reductionLabel: "REDUCTION",
        reductionPct: savedPlan.reductionPct,
        monthlyLabel: "MONTHLY SAVING",
        monthlyAmount: formatPaise(savedPlan.result.monthly_savings_paise),
        annualLabel: "12-MONTH POTENTIAL",
        annualAmount: formatPaise(savedPlan.result.annual_savings_paise),
        capLabel: "NEW MONTHLY CAP",
        capAmount: formatPaise(savedPlan.result.monthly_cap_paise),
        assumptionLabel:
          savedPlan.result.assumption_source === "statement_representative"
            ? "Assumes this statement period is representative of a typical month."
            : "Based on the monthly discretionary budget you entered.",
      }
    : null;

  return {
    brand: "BROKEYOU",
    title: "2027 FINANCIAL AUTOPSY",
    fictionalLabel: "FICTIONAL EXPERIENCE · SYNTHETIC DEMO",
    periodLabel: "STATEMENT PERIOD",
    periodValue: formatPeriod(autopsy.statement_period),
    discretionaryLabel: "CONFIRMED DISCRETIONARY",
    discretionaryValue: formatPaise(autopsy.confirmed_discretionary_paise),
    impulseLabel: "CONFIRMED IMPULSE",
    impulseValue: formatPaise(autopsy.confirmed_impulse_paise),
    worstLabel: "HIGHEST CONFIRMED IMPULSE",
    worstLines,
    reviewedLabel: "REVIEWED",
    reviewedValue: `${autopsy.reviewed_count} transaction${autopsy.reviewed_count === 1 ? "" : "s"}`,
    habitLabel: "HABIT",
    habitValue: habit || "Not chosen yet",
    plan,
    footerLines: [
      "No account numbers, UPI IDs or exact timestamps.",
      "Illustrative arithmetic only — not a prediction or investment advice.",
      "Fictional experience · BrokeYou 2027",
    ],
    receiptNo,
  };
}

/** Zigzag clip-path for the on-screen receipt card. */
export function zigzagClipPath(steps = 48, tooth = 10): string {
  const points: string[] = [];
  for (let i = 0; i <= steps; i++) {
    const x = ((i / steps) * 100).toFixed(3);
    const y = i % 2 === 0 ? `${tooth}px` : "0px";
    points.push(`${x}% ${y}`);
  }
  for (let i = steps; i >= 0; i--) {
    const x = ((i / steps) * 100).toFixed(3);
    const y = i % 2 === 0 ? `calc(100% - ${tooth}px)` : "100%";
    points.push(`${x}% ${y}`);
  }
  return `polygon(${points.join(", ")})`;
}

// ---------------------------------------------------------------------------
// Canvas layout (pure, testable with an injected measure function)
// ---------------------------------------------------------------------------

export type ReceiptOp =
  | {
      kind: "text";
      x: number;
      y: number;
      text: string;
      font: string;
      align: "left" | "center" | "right";
      color: string;
    }
  | { kind: "line"; x1: number; y: number; x2: number; color: string; dash: number[] }
  | { kind: "rect"; x: number; y: number; w: number; h: number; color: string };

export type MeasureText = (text: string, font: string) => number;

const INK = "#1a1712";
const MUTED = "#6b6257";
const SIGNAL = "#c93a1b";
const RULE = "#b9ae9c";

const FONT = {
  brand: '700 32px "JetBrains Mono Variable", monospace',
  title: '700 40px "JetBrains Mono Variable", monospace',
  small: '500 17px "JetBrains Mono Variable", monospace',
  label: '600 19px "JetBrains Mono Variable", monospace',
  value: '700 30px "JetBrains Mono Variable", monospace',
  big: '700 54px "JetBrains Mono Variable", monospace',
  body: '500 21px "JetBrains Mono Variable", monospace',
  tiny: '500 15px "JetBrains Mono Variable", monospace',
};

export function layoutReceipt(
  model: ReceiptModel,
  measure: MeasureText,
  width = 900,
): { ops: ReceiptOp[]; height: number } {
  const pad = 64;
  const tooth = 12;
  const contentW = width - pad * 2;
  const ops: ReceiptOp[] = [];
  let y = 86;

  const pushText = (
    text: string,
    font: string,
    opts: { align?: "left" | "center" | "right"; color?: string; x?: number } = {},
  ) => {
    ops.push({
      kind: "text",
      x: opts.x ?? pad,
      y,
      text,
      font,
      align: opts.align ?? "left",
      color: opts.color ?? INK,
    });
  };

  const center = (text: string, font: string, lh: number, color = INK) => {
    pushText(text, font, { align: "center", x: width / 2, color });
    y += lh;
  };

  const rule = () => {
    y += 8;
    ops.push({ kind: "line", x1: pad, y, x2: width - pad, color: RULE, dash: [8, 8] });
    y += 30;
  };

  const row = (label: string, value: string, valueFont: string, lh: number) => {
    pushText(label, FONT.label, { color: MUTED });
    pushText(value, valueFont, { align: "right", x: width - pad });
    y += lh;
  };

  const wrap = (text: string, font: string, lh: number, color = INK) => {
    const words = text.split(/\s+/).filter(Boolean);
    let line = "";
    for (const word of words) {
      const candidate = line ? `${line} ${word}` : word;
      if (line && measure(candidate, font) > contentW) {
        pushText(line, font, { color });
        y += lh;
        line = word;
      } else {
        line = candidate;
      }
    }
    if (line) {
      pushText(line, font, { color });
      y += lh;
    }
  };

  center(model.brand, FONT.brand, 44);
  center(model.title, FONT.title, 56);
  center(model.fictionalLabel, FONT.small, 30, SIGNAL);
  rule();

  pushText(model.periodLabel, FONT.label, { color: MUTED });
  y += 30;
  pushText(model.periodValue, FONT.body);
  y += 36;
  rule();

  pushText(model.discretionaryLabel, FONT.label, { color: MUTED });
  y += 52; // room for the 54px amount so it never overlaps the label
  pushText(model.discretionaryValue, FONT.big);
  y += 76;
  row(model.impulseLabel, model.impulseValue, FONT.value, 46);
  rule();

  pushText(model.worstLabel, FONT.label, { color: MUTED });
  y += 30;
  for (const line of model.worstLines) {
    wrap(line, FONT.body, 30);
  }
  rule();

  row(model.reviewedLabel, model.reviewedValue, FONT.body, 36);
  y += 6;
  pushText(model.habitLabel, FONT.label, { color: MUTED });
  y += 30;
  wrap(model.habitValue, FONT.body, 30);

  if (model.plan) {
    rule();
    pushText("REWRITE YOUR 2027", FONT.label, { color: SIGNAL });
    y += 34;
    row(model.plan.baselineLabel, model.plan.baselineAmount, FONT.body, 36);
    row(model.plan.reductionLabel, `${model.plan.reductionPct}%`, FONT.body, 36);
    row(model.plan.monthlyLabel, model.plan.monthlyAmount, FONT.body, 36);
    row(model.plan.annualLabel, model.plan.annualAmount, FONT.value, 46);
    row(model.plan.capLabel, model.plan.capAmount, FONT.body, 36);
    y += 4;
    wrap(model.plan.assumptionLabel, FONT.tiny, 24, MUTED);
  }

  rule();

  // Decorative barcode derived from the receipt number (no hidden data).
  let bx = pad;
  const barcodeH = 34;
  for (let i = 0; i < 80; i++) {
    const code = model.receiptNo.charCodeAt(i % model.receiptNo.length);
    const barW = 2 + ((i * 7 + code) % 5);
    if (bx + barW > width - pad) break;
    ops.push({ kind: "rect", x: bx, y, w: barW, h: barcodeH, color: INK });
    bx += barW + 3;
  }
  y += barcodeH + 28;

  for (const line of model.footerLines) {
    wrap(line, FONT.tiny, 24, MUTED);
  }
  y += 8;
  center(`RECEIPT NO. ${model.receiptNo}`, FONT.tiny, 24, MUTED);

  const height = Math.ceil(y + 56 + tooth);
  return { ops, height };
}

export interface RenderedReceipt {
  blob: Blob;
  dataUrl: string;
}

export async function renderReceiptPng(model: ReceiptModel, scale = 2): Promise<RenderedReceipt> {
  if (typeof document === "undefined") throw new Error("renderReceiptPng requires a browser");
  try {
    await document.fonts?.ready;
  } catch {
    // Font loading is best-effort; fall back to system monospace.
  }
  const width = 900;
  const probe = document.createElement("canvas").getContext("2d");
  if (!probe) throw new Error("Canvas 2D is not available in this browser");
  const measure: MeasureText = (text, font) => {
    probe.font = font;
    return probe.measureText(text).width;
  };
  const { ops, height } = layoutReceipt(model, measure, width);

  const canvas = document.createElement("canvas");
  canvas.width = width * scale;
  canvas.height = height * scale;
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("Canvas 2D is not available in this browser");
  ctx.scale(scale, scale);

  // Paper shape with zigzag top and bottom edges.
  const tooth = 12;
  const steps = 48;
  ctx.beginPath();
  ctx.moveTo(0, tooth);
  for (let i = 1; i <= steps; i++) {
    ctx.lineTo((i / steps) * width, i % 2 === 0 ? tooth : 0);
  }
  ctx.lineTo(width, height - tooth);
  for (let i = steps - 1; i >= 0; i--) {
    ctx.lineTo((i / steps) * width, i % 2 === 0 ? height - tooth : height);
  }
  ctx.closePath();
  ctx.fillStyle = "#f5efe2";
  ctx.fill();

  // Subtle paper grain.
  ctx.strokeStyle = "rgba(0, 0, 0, 0.03)";
  ctx.lineWidth = 1;
  for (let ly = 0; ly < height; ly += 4) {
    ctx.beginPath();
    ctx.moveTo(0, ly + 0.5);
    ctx.lineTo(width, ly + 0.5);
    ctx.stroke();
  }

  for (const op of ops) {
    if (op.kind === "text") {
      ctx.font = op.font;
      ctx.fillStyle = op.color;
      ctx.textAlign = op.align;
      ctx.textBaseline = "alphabetic";
      ctx.fillText(op.text, op.x, op.y);
    } else if (op.kind === "line") {
      ctx.strokeStyle = op.color;
      ctx.lineWidth = 2;
      ctx.setLineDash(op.dash);
      ctx.beginPath();
      ctx.moveTo(op.x1, op.y);
      ctx.lineTo(op.x2, op.y);
      ctx.stroke();
      ctx.setLineDash([]);
    } else {
      ctx.fillStyle = op.color;
      ctx.fillRect(op.x, op.y, op.w, op.h);
    }
  }

  const blob = await new Promise<Blob>((resolve, reject) => {
    canvas.toBlob((b) => {
      if (b) resolve(b);
      else reject(new Error("Could not render receipt PNG"));
    }, "image/png");
  });
  return { blob, dataUrl: canvas.toDataURL("image/png") };
}

export function downloadBlob(blob: Blob, fileName: string): void {
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = fileName;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 2000);
}
