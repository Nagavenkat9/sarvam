import type { ReactNode } from "react";
import { AlertIcon, CheckIcon, RefreshIcon } from "./Icons";

type Tone = "error" | "info" | "success";

const TONE_CLASSES: Record<Tone, string> = {
  error: "border-signal/40 bg-signal/10 text-signal-soft",
  info: "border-amber/30 bg-amber/10 text-amber",
  success: "border-mint/30 bg-mint/10 text-mint",
};

export function Banner({
  tone = "error",
  children,
  onRetry,
  retryLabel = "Try again",
}: {
  tone?: Tone;
  children: ReactNode;
  onRetry?: () => void;
  retryLabel?: string;
}) {
  return (
    <div
      role={tone === "error" ? "alert" : "status"}
      className={`flex items-start gap-3 rounded-2xl border px-4 py-3 text-sm leading-relaxed ${TONE_CLASSES[tone]}`}
    >
      <span className="mt-0.5 shrink-0">
        {tone === "success" ? <CheckIcon className="h-4 w-4" /> : <AlertIcon className="h-4 w-4" />}
      </span>
      <div className="min-w-0 flex-1">{children}</div>
      {onRetry ? (
        <button
          type="button"
          onClick={onRetry}
          className="inline-flex shrink-0 items-center gap-1 rounded-full border border-current/30 px-2.5 py-1 text-xs font-semibold hover:bg-white/5"
        >
          <RefreshIcon className="h-3.5 w-3.5" />
          {retryLabel}
        </button>
      ) : null}
    </div>
  );
}

export function Spinner({ className = "h-4 w-4" }: { className?: string }) {
  return (
    <svg className={`animate-spin ${className}`} viewBox="0 0 24 24" fill="none" aria-hidden="true">
      <circle cx="12" cy="12" r="9" stroke="currentColor" strokeOpacity="0.25" strokeWidth="3" />
      <path d="M21 12a9 9 0 0 0-9-9" stroke="currentColor" strokeWidth="3" strokeLinecap="round" />
    </svg>
  );
}
