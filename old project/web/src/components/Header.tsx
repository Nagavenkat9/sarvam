import type { Language } from "../api/types";
import { LANGUAGE_LABELS } from "../lib/i18n";
import { t } from "../lib/ui";
import { PhoneIcon } from "./Icons";

interface HeaderProps {
  mode: string | null;
  apiOffline: boolean;
  lang: Language;
  languages: Language[];
  onLangChange: (lang: Language) => void;
}

export function Header({ mode, apiOffline, lang, languages, onLangChange }: HeaderProps) {
  return (
    <header className="mx-auto flex w-full max-w-6xl flex-wrap items-center justify-between gap-3 px-5 py-5 sm:px-8">
      <div className="flex items-center gap-3">
        <span className="grid h-10 w-10 place-items-center rounded-2xl bg-signal text-ink-950 shadow-[0_0_30px_rgba(255,90,54,0.35)]">
          <PhoneIcon className="h-5 w-5" />
        </span>
        <span>
          <span className="block text-[15px] font-bold leading-tight tracking-tight">BrokeYou</span>
          <span className="block text-[10px] font-semibold uppercase tracking-[0.22em] text-mist">
            {t(lang, "brand_tagline")}
          </span>
        </span>
      </div>
      <div className="flex flex-wrap items-center justify-end gap-2">
        <div
          className="flex items-center gap-1 rounded-full border border-white/10 bg-white/[0.03] p-1"
          role="group"
          aria-label="Interface language"
        >
          {languages.map((l) => (
            <button
              key={l}
              type="button"
              onClick={() => onLangChange(l)}
              aria-pressed={lang === l}
              className={`rounded-full px-2.5 py-1 text-[11px] font-semibold transition ${
                lang === l
                  ? "bg-paper text-ink-950"
                  : "text-mist hover:bg-white/10 hover:text-paper"
              }`}
            >
              {LANGUAGE_LABELS[l]}
            </button>
          ))}
        </div>
        {apiOffline ? (
          <span className="badge border-signal/40 text-signal-soft">{t(lang, "badge_offline")}</span>
        ) : mode === "sarvam" ? (
          <span
            className="badge hidden border-mint/30 text-mint sm:inline-flex"
            title="Sarvam providers are configured. Audio, extraction, scoring and cloning follow the server flags."
          >
            {t(lang, "badge_live")}
          </span>
        ) : mode === "local-deterministic" ? (
          <span
            className="badge hidden border-mint/30 text-mint sm:inline-flex"
            title="No voice provider is configured in this build — captions and text only."
          >
            {t(lang, "badge_local")}
          </span>
        ) : null}
        <span className="badge border-amber/30 text-amber">{t(lang, "badge_fictional")}</span>
      </div>
    </header>
  );
}
