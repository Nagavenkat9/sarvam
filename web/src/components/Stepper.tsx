import type { Language } from "../api/types";
import { t, type UiKey } from "../lib/ui";
import { CheckIcon } from "./Icons";

const STEPS: Array<{ n: 1 | 2 | 3; key: UiKey }> = [
  { n: 1, key: "step_1" },
  { n: 2, key: "step_2" },
  { n: 3, key: "step_3" },
];

export function Stepper({ current, lang }: { current: 1 | 2 | 3; lang: Language }) {
  return (
    <ol className="flex flex-wrap items-center gap-2 text-xs font-semibold uppercase tracking-[0.14em] text-fog">
      {STEPS.map((step, i) => {
        const done = step.n < current;
        const active = step.n === current;
        return (
          <li key={step.n} className="flex items-center gap-2">
            <span
              className={`grid h-6 w-6 place-items-center rounded-full border text-[11px] ${
                done
                  ? "border-mint/40 bg-mint/15 text-mint"
                  : active
                    ? "border-signal bg-signal text-ink-950"
                    : "border-white/15 text-fog"
              }`}
              aria-hidden="true"
            >
              {done ? <CheckIcon className="h-3.5 w-3.5" /> : step.n}
            </span>
            <span className={active ? "text-paper" : done ? "text-mist" : ""}>{t(lang, step.key)}</span>
            {i < STEPS.length - 1 ? <span className="mx-1 h-px w-5 bg-white/15 sm:w-8" aria-hidden="true" /> : null}
          </li>
        );
      })}
    </ol>
  );
}
