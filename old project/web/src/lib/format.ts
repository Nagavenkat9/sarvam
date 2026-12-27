// Display formatting helpers. All arithmetic stays in integer paise.

export const MAX_AMOUNT_PAISE = 10_000_000_000; // ₹10,00,00,000
export const MAX_BASELINE_PAISE = 100_000_000_000; // ₹1,00,00,00,000

/** Group an integer digit string in the Indian numbering system (12,34,567). */
export function groupIndian(intDigits: string): string {
  const digits = intDigits.replace(/^0+(?=\d)/, "");
  if (digits.length <= 3) return digits;
  const last3 = digits.slice(-3);
  const rest = digits.slice(0, -3);
  const groups: string[] = [];
  let i = rest.length;
  while (i > 0) {
    const start = Math.max(0, i - 2);
    groups.unshift(rest.slice(start, i));
    i = start;
  }
  return `${groups.join(",")},${last3}`;
}

/** Format integer paise as an Indian rupee string, e.g. 129900 -> "₹1,299". */
export function formatPaise(paise: number): string {
  if (!Number.isSafeInteger(paise) || paise < 0) return "₹—";
  const whole = Math.floor(paise / 100);
  const frac = paise % 100;
  const base = `₹${groupIndian(String(whole))}`;
  return frac === 0 ? base : `${base}.${String(frac).padStart(2, "0")}`;
}

/** Format paise without the rupee symbol, e.g. 129900 -> "1,299". */
export function formatPaiseNumber(paise: number): string {
  return formatPaise(paise).replace("₹", "");
}

/** Parse a rupee input string ("1,299.50") into integer paise. Null if invalid. */
export function parseRupeesToPaise(input: string): number | null {
  const cleaned = input.replace(/[,\s₹]/g, "");
  if (!/^\d{1,9}(\.\d{1,2})?$/.test(cleaned)) return null;
  const [wholePart, fracPart = ""] = cleaned.split(".");
  const whole = Number(wholePart);
  const frac = Number((fracPart + "00").slice(0, 2));
  const paise = whole * 100 + frac;
  if (!Number.isSafeInteger(paise) || paise < 0 || paise > MAX_AMOUNT_PAISE) return null;
  return paise;
}

/** Convert paise to a plain rupee input string ("842" or "842.50"). */
export function paiseToRupeeInput(paise: number): string {
  const whole = Math.floor(paise / 100);
  const frac = paise % 100;
  return frac === 0 ? String(whole) : `${whole}.${String(frac).padStart(2, "0")}`;
}

const MONTHS_SHORT = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
];

/** "2026-12-18" -> "18 Dec 2026". Returns "—" when absent/invalid. */
export function formatDateShort(dateLocal: string | null): string {
  if (!dateLocal) return "—";
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateLocal);
  if (!m) return "—";
  const month = Number(m[2]);
  const day = Number(m[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return "—";
  return `${day} ${MONTHS_SHORT[month - 1]} ${m[1]}`;
}

/** "26 Nov 2026 – 25 Dec 2026", or "Period not set". */
export function formatPeriod(period: { start: string | null; end: string | null } | null): string {
  if (!period || (!period.start && !period.end)) return "Period not set";
  if (period.start && period.end) return `${formatDateShort(period.start)} – ${formatDateShort(period.end)}`;
  if (period.start) return `From ${formatDateShort(period.start)}`;
  return `Until ${formatDateShort(period.end)}`;
}

/** Local wall-clock time carried by an offset-aware timestamp ("02:14"). */
export function formatTimeLocal(timestamp: string | null): string | null {
  if (!timestamp) return null;
  const m = /T(\d{2}:\d{2})/.exec(timestamp);
  return m ? m[1]! : null;
}

export function formatDuration(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  const m = Math.floor(s / 60);
  return `${m}:${String(s % 60).padStart(2, "0")}`;
}

/** "2026-12-18T02:14:00+05:30" -> "2026-12-18" (local date in its own offset). */
export function localDateOfTimestamp(timestamp: string): string {
  return timestamp.slice(0, 10);
}

export function isValidDateString(value: string): boolean {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!m) return false;
  const y = Number(m[1]);
  const mo = Number(m[2]);
  const d = Number(m[3]);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return false;
  const dt = new Date(Date.UTC(y, mo - 1, d));
  return dt.getUTCFullYear() === y && dt.getUTCMonth() === mo - 1 && dt.getUTCDate() === d;
}
