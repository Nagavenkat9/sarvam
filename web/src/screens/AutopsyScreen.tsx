import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { ApiError, api, errorMessage } from "../api/client";
import type { AssumptionSource, AudioPayload, AutopsyResponse, Language } from "../api/types";
import { Banner, Spinner } from "../components/Banner";
import {
  AlertIcon,
  CheckIcon,
  DownloadIcon,
  FileTextIcon,
  PlayIcon,
  ReceiptIcon,
  RefreshIcon,
  ShieldIcon,
  SparkIcon,
  TrashIcon,
} from "../components/Icons";
import { formatDateShort, formatPaise, formatPeriod, parseRupeesToPaise } from "../lib/format";
import { LANGUAGE_LABELS } from "../lib/i18n";
import { buildCommitmentText, buildPromiseLine, makeReceiptNo } from "../lib/promise";
import {
  buildReceiptModel,
  downloadBlob,
  renderReceiptPng,
  zigzagClipPath,
  type SavedPlanState,
} from "../lib/receipt";
import { computeSavingsPreview } from "../lib/savings";
import { t } from "../lib/ui";
import type { SessionBase } from "../types";

interface AutopsyScreenProps {
  session: SessionBase;
  lang: Language;
  endedReason: string | null;
  providerMode: string | null;
  onReset: (cleanup?: string) => void;
}

interface ExportPreview {
  dataUrl: string;
  blob: Blob;
  fileName: string;
}

function Dashed() {
  return <div className="my-4 border-t border-dashed border-[#b9ae9c]" aria-hidden="true" />;
}

function ReceiptLabel({ children }: { children: string }) {
  return (
    <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-[#6b6257]">{children}</p>
  );
}

function ReceiptRow({
  label,
  value,
  strong = false,
}: {
  label: string;
  value: string;
  strong?: boolean;
}) {
  return (
    <div className="flex items-baseline justify-between gap-3">
      <span className="text-[11px] uppercase tracking-wider text-[#6b6257]">{label}</span>
      <span className={strong ? "text-base font-bold" : "font-semibold"}>{value}</span>
    </div>
  );
}

function audioToBlob(audio: AudioPayload): Blob {
  const binary = atob(audio.base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return new Blob([bytes], { type: audio.mime });
}

export function AutopsyScreen({
  session,
  lang,
  endedReason,
  providerMode,
  onReset,
}: AutopsyScreenProps) {
  const [autopsy, setAutopsy] = useState<AutopsyResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [baselineMode, setBaselineMode] = useState<"statement" | "custom" | null>(null);
  const [customBaseline, setCustomBaseline] = useState("");
  const [reductionPct, setReductionPct] = useState(20);
  const [habit, setHabit] = useState("");
  const [savedPlan, setSavedPlan] = useState<SavedPlanState | null>(null);
  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);

  const [exporting, setExporting] = useState(false);
  const [exportError, setExportError] = useState<string | null>(null);
  const [exportPreview, setExportPreview] = useState<ExportPreview | null>(null);
  const [playingAudio, setPlayingAudio] = useState(false);
  const audioRef = useRef<HTMLAudioElement | null>(null);

  const [translatedHabit, setTranslatedHabit] = useState<string | null>(null);
  const [translating, setTranslating] = useState(false);
  const [translateError, setTranslateError] = useState<string | null>(null);

  const [deleteConfirm, setDeleteConfirm] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);

  const [receiptNo] = useState(() => makeReceiptNo());

  const loadAutopsy = useCallback(() => {
    setLoading(true);
    setError(null);
    api
      .getAutopsy(session.sessionId, session.token)
      .then((res) => setAutopsy(res))
      .catch((err: unknown) => setError(errorMessage(err)))
      .finally(() => setLoading(false));
  }, [session.sessionId, session.token]);

  useEffect(() => {
    loadAutopsy();
  }, [loadAutopsy]);

  useEffect(() => {
    if (!exportPreview) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setExportPreview(null);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [exportPreview]);

  useEffect(() => {
    return () => {
      if (audioRef.current) {
        audioRef.current.pause();
        audioRef.current = null;
      }
    };
  }, []);

  const statementBaselinePaise = autopsy?.confirmed_discretionary_paise ?? 0;
  const baselinePaise =
    baselineMode === "statement"
      ? statementBaselinePaise
      : baselineMode === "custom"
        ? parseRupeesToPaise(customBaseline)
        : null;
  const reductionBps = reductionPct * 100;
  const preview =
    baselinePaise !== null && baselinePaise >= 0
      ? computeSavingsPreview(baselinePaise, reductionBps)
      : null;
  const assumptionSource: AssumptionSource =
    baselineMode === "statement" ? "statement_representative" : "user_budget";
  const trimmedHabit = habit.trim();

  const planDirty =
    savedPlan === null ||
    preview === null ||
    baselinePaise === null ||
    savedPlan.baselinePaise !== baselinePaise ||
    savedPlan.reductionPct !== reductionPct ||
    savedPlan.result.monthly_savings_paise !== preview.monthlySavingsPaise ||
    savedPlan.result.monthly_cap_paise !== preview.monthlyCapPaise ||
    savedPlan.result.assumption_source !== assumptionSource ||
    savedPlan.result.habit !== trimmedHabit;

  const receiptModel = useMemo(
    () =>
      autopsy
        ? buildReceiptModel({
            autopsy,
            habit: savedPlan?.result.habit ?? trimmedHabit,
            savedPlan,
            receiptNo,
          })
        : null,
    [autopsy, savedPlan, trimmedHabit, receiptNo],
  );

  async function savePlan() {
    if (!autopsy || baselinePaise === null || !trimmedHabit) return;
    setSaving(true);
    setSaveError(null);
    try {
      const result = await api.saveSavings(session.sessionId, session.token, {
        monthly_discretionary_paise: baselinePaise,
        reduction_bps: reductionBps,
        assumption_source: assumptionSource,
        habit: trimmedHabit,
      });
      setSavedPlan({ result, baselinePaise, reductionPct });
    } catch (err) {
      setSaveError(errorMessage(err));
    } finally {
      setSaving(false);
    }
  }

  async function openExportPreview() {
    if (!receiptModel) return;
    setExporting(true);
    setExportError(null);
    try {
      const rendered = await renderReceiptPng(receiptModel);
      setExportPreview({
        ...rendered,
        fileName: `brokeyou-autopsy-${receiptNo}.png`,
      });
    } catch (err) {
      setExportError(errorMessage(err));
    } finally {
      setExporting(false);
    }
  }

  function confirmDownload() {
    if (!exportPreview) return;
    downloadBlob(exportPreview.blob, exportPreview.fileName);
    setExportPreview(null);
  }

  function downloadCommitment() {
    if (!trimmedHabit) return;
    const promiseLine = buildPromiseLine(session.language, trimmedHabit);
    const text = buildCommitmentText({
      habit: trimmedHabit,
      promiseLine,
      savedPlan: savedPlan?.result ?? null,
      receiptNo,
    });
    downloadBlob(
      new Blob([text], { type: "text/plain;charset=utf-8" }),
      `brokeyou-promise-${receiptNo}.txt`,
    );
  }

  function toggleExportAudio() {
    const audio = autopsy?.export_audio;
    if (!audio) return;
    if (playingAudio && audioRef.current) {
      audioRef.current.pause();
      audioRef.current = null;
      setPlayingAudio(false);
      return;
    }
    const url = URL.createObjectURL(audioToBlob(audio));
    const el = new Audio(url);
    audioRef.current = el;
    el.onended = () => {
      URL.revokeObjectURL(url);
      audioRef.current = null;
      setPlayingAudio(false);
    };
    el.onerror = () => {
      URL.revokeObjectURL(url);
      audioRef.current = null;
      setPlayingAudio(false);
    };
    setPlayingAudio(true);
    void el.play().catch(() => {
      URL.revokeObjectURL(url);
      audioRef.current = null;
      setPlayingAudio(false);
    });
  }

  function downloadExportAudio() {
    const audio = autopsy?.export_audio;
    if (!audio) return;
    downloadBlob(audioToBlob(audio), `brokeyou-roast-${receiptNo}.wav`);
  }

  async function translateHabit() {
    if (!trimmedHabit || translating) return;
    setTranslating(true);
    setTranslateError(null);
    setTranslatedHabit(null);
    try {
      const res = await api.translateHabit(
        session.sessionId,
        session.token,
        trimmedHabit,
        session.language,
      );
      setTranslatedHabit(res.translated_text);
    } catch (err) {
      const e = err instanceof ApiError ? err : null;
      if (e?.code === "PROVIDER_UNAVAILABLE") setTranslateError(t(lang, "habit_translate_unavailable"));
      else setTranslateError(errorMessage(err));
    } finally {
      setTranslating(false);
    }
  }

  async function deleteAndReset() {
    setDeleting(true);
    setDeleteError(null);
    try {
      const res = await api.deleteSession(session.sessionId, session.token);
      onReset(res.provider_cleanup);
    } catch (err) {
      if (err instanceof ApiError && (err.status === 404 || err.status === 410)) {
        onReset();
        return;
      }
      setDeleteError(errorMessage(err));
      setDeleting(false);
    }
  }

  if (loading) {
    return (
      <div className="mx-auto w-full max-w-6xl px-5 pb-24 sm:px-8">
        <div className="h-10 w-64 animate-pulse rounded-xl bg-white/[0.05]" />
        <div className="mt-6 grid gap-6 lg:grid-cols-[minmax(0,420px)_minmax(0,1fr)]">
          <div className="h-[560px] animate-pulse rounded-3xl bg-white/[0.04]" />
          <div className="h-[420px] animate-pulse rounded-3xl bg-white/[0.04]" />
        </div>
      </div>
    );
  }

  if (error || !autopsy || !receiptModel) {
    return (
      <div className="mx-auto w-full max-w-lg px-5 pb-24 pt-10 sm:px-8">
        <div className="card p-6 text-center">
          <span className="mx-auto grid h-12 w-12 place-items-center rounded-full bg-signal/15 text-signal">
            <AlertIcon className="h-6 w-6" />
          </span>
          <h1 className="mt-4 text-xl font-bold">{t(lang, "load_error_title")}</h1>
          <p className="mt-2 text-sm text-mist">{error ?? t(lang, "load_error_body")}</p>
          <div className="mt-5 flex flex-wrap justify-center gap-2">
            <button type="button" className="btn btn-primary px-5 py-2.5 text-sm" onClick={loadAutopsy}>
              <RefreshIcon className="h-4 w-4" /> {t(lang, "try_again")}
            </button>
            <button type="button" className="btn btn-secondary px-5 py-2.5 text-sm" onClick={() => onReset()}>
              {t(lang, "start_over")}
            </button>
          </div>
        </div>
      </div>
    );
  }

  const promiseLine = trimmedHabit ? buildPromiseLine(session.language, trimmedHabit) : null;
  const baselineLabel =
    baselineMode === "statement" ? t(lang, "baseline_statement") : t(lang, "baseline_custom");
  const canTranslate =
    providerMode === "sarvam" &&
    trimmedHabit.length > 0 &&
    !/[0-9₹$%]/.test(trimmedHabit) &&
    !translating;

  return (
    <div className="mx-auto w-full max-w-6xl px-5 pb-24 sm:px-8">
      <div className="mb-6 flex flex-wrap items-end justify-between gap-4">
        <div>
          <p className="text-[11px] font-semibold uppercase tracking-[0.24em] text-signal-soft">
            {t(lang, "autopsy_eyebrow")}
          </p>
          <h1 className="mt-2 text-3xl font-bold tracking-tight sm:text-4xl">
            {t(lang, "autopsy_title")}
          </h1>
          <p className="mt-1 max-w-xl text-sm text-mist">{t(lang, "autopsy_sub")}</p>
        </div>
        <button
          type="button"
          className="btn btn-secondary px-4 py-2 text-xs"
          onClick={() => setDeleteConfirm(true)}
        >
          <RefreshIcon className="h-4 w-4" />
          {t(lang, "start_over")}
        </button>
      </div>

      {endedReason === "no_targets" ? (
        <div className="mb-6">
          <Banner tone="info">{t(lang, "neutral_banner")}</Banner>
        </div>
      ) : null}

      <div className="grid gap-6 lg:grid-cols-[minmax(0,420px)_minmax(0,1fr)] lg:items-start">
        {/* Receipt column */}
        <div className="lg:sticky lg:top-6">
          <div className="relative">
            <div
              className="receipt-paper relative px-6 py-10 font-mono text-[13px] leading-relaxed sm:px-8"
              style={{ clipPath: zigzagClipPath() }}
            >
              <div className="pointer-events-none absolute right-3 top-4 -rotate-6 rounded-md border-2 border-signal/70 px-2 py-0.5 text-[9px] font-bold uppercase tracking-[0.16em] text-signal/80">
                Fictional
              </div>
              <div className="text-center">
                <p className="text-xl font-bold tracking-[0.28em]">BROKEYOU</p>
                <p className="mt-1 text-[15px] font-bold tracking-[0.12em]">2027 FINANCIAL AUTOPSY</p>
                <p className="mt-1 text-[10px] font-semibold uppercase tracking-[0.16em] text-signal">
                  Fictional experience · synthetic demo
                </p>
              </div>
              <Dashed />
              <ReceiptLabel>Statement period</ReceiptLabel>
              <p className="text-[15px] font-semibold">{formatPeriod(autopsy.statement_period)}</p>
              <Dashed />
              <ReceiptLabel>Confirmed discretionary</ReceiptLabel>
              <p className="text-4xl font-bold tracking-tight">
                {formatPaise(autopsy.confirmed_discretionary_paise)}
              </p>
              <div className="mt-2 flex items-baseline justify-between gap-3">
                <span className="text-[11px] uppercase tracking-wider text-[#6b6257]">
                  Confirmed impulse
                </span>
                <span className="text-lg font-bold">
                  {formatPaise(autopsy.confirmed_impulse_paise)}
                </span>
              </div>
              <Dashed />
              <ReceiptLabel>Highest confirmed impulse</ReceiptLabel>
              {autopsy.worst_txn ? (
                <>
                  <p className="font-semibold">{autopsy.worst_txn.merchant}</p>
                  <p className="text-[#6b6257]">
                    {formatDateShort(autopsy.worst_txn.date_local)} ·{" "}
                    {formatPaise(autopsy.worst_txn.amount_paise)}
                  </p>
                </>
              ) : (
                <p className="text-[#6b6257]">None confirmed — nothing to roast.</p>
              )}
              <Dashed />
              <div className="flex items-baseline justify-between gap-3">
                <span className="text-[11px] uppercase tracking-wider text-[#6b6257]">Reviewed</span>
                <span className="font-semibold">{autopsy.reviewed_count} transactions</span>
              </div>
              <div className="mt-3">
                <ReceiptLabel>Habit</ReceiptLabel>
                <p className="font-semibold">
                  {savedPlan?.result.habit ?? (trimmedHabit || "Not chosen yet")}
                </p>
              </div>
              {savedPlan ? (
                <>
                  <Dashed />
                  <p className="text-[11px] font-bold uppercase tracking-[0.16em] text-signal">
                    Rewrite your 2027
                  </p>
                  <div className="mt-2 space-y-1">
                    <ReceiptRow
                      label="Baseline (monthly)"
                      value={formatPaise(savedPlan.baselinePaise)}
                    />
                    <ReceiptRow label="Reduction" value={`${savedPlan.reductionPct}%`} />
                    <ReceiptRow
                      label="Monthly saving"
                      value={formatPaise(savedPlan.result.monthly_savings_paise)}
                    />
                    <ReceiptRow
                      label="12-month potential"
                      value={formatPaise(savedPlan.result.annual_savings_paise)}
                      strong
                    />
                    <ReceiptRow
                      label="New monthly cap"
                      value={formatPaise(savedPlan.result.monthly_cap_paise)}
                    />
                  </div>
                  <p className="mt-2 text-[10px] leading-relaxed text-[#6b6257]">
                    {savedPlan.result.assumption_source === "statement_representative"
                      ? "Assumes this statement period is representative of a typical month."
                      : "Based on the monthly discretionary budget you entered."}
                  </p>
                </>
              ) : null}
              <Dashed />
              <div className="barcode text-[#1a1712]" aria-hidden="true" />
              <p className="mt-3 text-[10px] leading-relaxed text-[#6b6257]">
                No account numbers, UPI IDs or exact timestamps.
                <br />
                Illustrative arithmetic only — not a prediction or investment advice.
              </p>
              <p className="mt-2 text-center text-[10px] tracking-[0.14em] text-[#6b6257]">
                RECEIPT NO. {receiptNo}
              </p>
            </div>
          </div>

          <div className="mt-5 flex flex-col gap-2">
            <button
              type="button"
              className="btn btn-primary px-5 py-3 text-sm"
              onClick={() => void openExportPreview()}
              disabled={exporting}
            >
              {exporting ? <Spinner /> : <DownloadIcon className="h-4 w-4" />}
              {exporting ? t(lang, "export_rendering") : t(lang, "export_png")}
            </button>
            <button
              type="button"
              className="btn btn-secondary px-5 py-2.5 text-sm"
              onClick={downloadCommitment}
              disabled={!trimmedHabit}
              title={trimmedHabit ? undefined : t(lang, "save_hint_habit")}
            >
              <FileTextIcon className="h-4 w-4" />
              {t(lang, "export_commitment")}
            </button>
            {autopsy.export_audio ? (
              <div className="rounded-2xl border border-mint/30 bg-mint/[0.06] p-3">
                <p className="text-[11px] font-semibold uppercase tracking-[0.16em] text-mint">
                  {t(lang, "export_audio_note")}
                </p>
                <div className="mt-2 flex flex-wrap gap-2">
                  <button
                    type="button"
                    className="btn btn-secondary px-3 py-2 text-xs"
                    onClick={toggleExportAudio}
                  >
                    <PlayIcon className="h-3.5 w-3.5" />
                    {playingAudio ? "Stop" : t(lang, "export_audio_play")}
                  </button>
                  <button
                    type="button"
                    className="btn btn-secondary px-3 py-2 text-xs"
                    onClick={downloadExportAudio}
                  >
                    <DownloadIcon className="h-3.5 w-3.5" />
                    {t(lang, "export_audio")}
                  </button>
                </div>
              </div>
            ) : null}
            {exportError ? <Banner tone="error">{exportError}</Banner> : null}
            <p className="text-center text-[11px] text-fog">{t(lang, "export_note")}</p>
          </div>
        </div>

        {/* Rewrite column */}
        <div className="space-y-6">
          <section className="card p-5 sm:p-6" aria-labelledby="rewrite-heading">
            <div className="flex items-start justify-between gap-3">
              <div>
                <h2 id="rewrite-heading" className="text-xl font-bold tracking-tight sm:text-2xl">
                  {t(lang, "rewrite_title")}
                </h2>
                <p className="mt-1 max-w-xl text-sm text-mist">{t(lang, "rewrite_sub")}</p>
              </div>
              <span className="hidden shrink-0 rounded-full border border-mint/30 bg-mint/10 p-2 text-mint sm:grid">
                <SparkIcon className="h-5 w-5" />
              </span>
            </div>

            {/* Baseline */}
            <div className="mt-5">
              <p className="text-xs font-semibold uppercase tracking-[0.16em] text-mist">
                {t(lang, "baseline_title")}
              </p>
              <div className="mt-3 grid gap-3 sm:grid-cols-2">
                <button
                  type="button"
                  onClick={() => setBaselineMode("statement")}
                  aria-pressed={baselineMode === "statement"}
                  className={`rounded-2xl border p-4 text-left transition ${
                    baselineMode === "statement"
                      ? "border-amber/60 bg-amber/[0.08]"
                      : "border-white/10 bg-white/[0.02] hover:border-white/25"
                  }`}
                >
                  <span className="flex items-center justify-between gap-2">
                    <span className="text-sm font-semibold">{t(lang, "baseline_statement")}</span>
                    {baselineMode === "statement" ? (
                      <CheckIcon className="h-4 w-4 shrink-0 text-amber" />
                    ) : null}
                  </span>
                  <span className="mt-2 block font-mono text-2xl font-bold tracking-tight">
                    {formatPaise(statementBaselinePaise)}
                  </span>
                  <span className="mt-1 block text-xs text-mist">
                    {t(lang, "baseline_statement_hint")}
                  </span>
                </button>

                <div
                  className={`rounded-2xl border p-4 transition ${
                    baselineMode === "custom"
                      ? "border-amber/60 bg-amber/[0.08]"
                      : "border-white/10 bg-white/[0.02]"
                  }`}
                >
                  <button
                    type="button"
                    onClick={() => setBaselineMode("custom")}
                    aria-pressed={baselineMode === "custom"}
                    className="flex w-full items-center justify-between gap-2 text-left"
                  >
                    <span className="text-sm font-semibold">{t(lang, "baseline_custom")}</span>
                    {baselineMode === "custom" ? (
                      <CheckIcon className="h-4 w-4 shrink-0 text-amber" />
                    ) : null}
                  </button>
                  <p className="mt-1 text-xs text-mist">{t(lang, "baseline_custom_hint")}</p>
                  {baselineMode === "custom" ? (
                    <label className="mt-3 block">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "baseline_custom_label")}
                      </span>
                      <input
                        className="field font-mono"
                        value={customBaseline}
                        inputMode="decimal"
                        placeholder={t(lang, "baseline_custom_placeholder")}
                        onChange={(e) => setCustomBaseline(e.target.value)}
                        aria-label={t(lang, "baseline_custom_label")}
                      />
                      {customBaseline.trim() !== "" && parseRupeesToPaise(customBaseline) === null ? (
                        <span className="mt-1 block text-[11px] text-signal-soft">
                          {t(lang, "err_amount")}
                        </span>
                      ) : null}
                    </label>
                  ) : null}
                </div>
              </div>
            </div>

            {/* Reduction */}
            <div className="mt-6">
              <div className="flex items-center justify-between gap-3">
                <p className="text-xs font-semibold uppercase tracking-[0.16em] text-mist">
                  {t(lang, "reduction_title")}
                </p>
                <span className="font-mono text-sm font-bold text-amber">
                  {t(lang, "reduction_cut", { pct: reductionPct })}
                </span>
              </div>
              <input
                type="range"
                min={0}
                max={100}
                step={5}
                value={reductionPct}
                onChange={(e) => setReductionPct(Number(e.target.value))}
                className="mt-3 w-full accent-amber"
                aria-label={t(lang, "reduction_title")}
              />
              <div className="mt-2 flex flex-wrap items-center justify-between gap-2">
                <div className="flex gap-1.5">
                  {[10, 20, 30, 50].map((pct) => (
                    <button
                      key={pct}
                      type="button"
                      onClick={() => setReductionPct(pct)}
                      className={`rounded-full border px-3 py-1 text-xs font-semibold transition ${
                        reductionPct === pct
                          ? "border-amber bg-amber text-ink-950"
                          : "border-white/12 bg-white/[0.03] text-mist hover:border-white/30"
                      }`}
                    >
                      {pct}%
                    </button>
                  ))}
                </div>
                <span className="text-[11px] text-fog">{t(lang, "reduction_hint")}</span>
              </div>
            </div>

            {/* Two futures */}
            <div className="mt-6">
              <p className="text-xs font-semibold uppercase tracking-[0.16em] text-mist">
                {t(lang, "futures_title")}
              </p>
              {preview && baselinePaise !== null ? (
                <div className="mt-3 grid gap-3 sm:grid-cols-2">
                  <div className="rounded-2xl border border-white/10 bg-white/[0.02] p-4">
                    <p className="text-xs font-semibold uppercase tracking-wider text-mist">
                      {t(lang, "future_keep")}
                    </p>
                    <p className="mt-2 font-mono text-3xl font-bold tracking-tight">
                      {formatPaise(preview.twelveMonthKeepPaise)}
                    </p>
                    <p className="mt-1 text-xs text-mist">{t(lang, "future_spent")}</p>
                    <p className="mt-3 text-xs text-fog">
                      {t(lang, "future_keep_sub", { amount: formatPaise(baselinePaise) })}
                    </p>
                  </div>
                  <div className="rounded-2xl border border-mint/40 bg-mint/[0.07] p-4">
                    <p className="text-xs font-semibold uppercase tracking-wider text-mint">
                      {t(lang, "future_change")}
                    </p>
                    <p className="mt-2 font-mono text-3xl font-bold tracking-tight text-mint">
                      {formatPaise(preview.annualSavingsPaise)}
                    </p>
                    <p className="mt-1 text-xs text-mist">{t(lang, "future_saved")}</p>
                    <p className="mt-3 text-xs text-mist">
                      {t(lang, "future_change_sub", {
                        monthly: formatPaise(preview.monthlySavingsPaise),
                        cap: formatPaise(preview.monthlyCapPaise),
                      })}
                    </p>
                    <p className="mt-1 text-xs text-fog">
                      {t(lang, "future_change_spend", {
                        amount: formatPaise(preview.twelveMonthChangePaise),
                      })}
                    </p>
                  </div>
                </div>
              ) : (
                <div className="mt-3 rounded-2xl border border-dashed border-white/12 bg-white/[0.02] p-5 text-sm text-mist">
                  {t(lang, "futures_empty")}
                </div>
              )}
              <p className="mt-3 text-[11px] leading-relaxed text-fog">
                {t(lang, "futures_disclaimer")}
              </p>
            </div>

            {/* Habit & promise */}
            <div className="mt-6 border-t border-white/10 pt-5">
              <p className="text-xs font-semibold uppercase tracking-[0.16em] text-mist">
                {t(lang, "habit_title")}
              </p>
              <div className="mt-3 flex flex-wrap gap-2">
                {autopsy.habit_options.map((option) => (
                  <button
                    key={option}
                    type="button"
                    onClick={() => {
                      setHabit(option);
                      setTranslatedHabit(null);
                      setTranslateError(null);
                    }}
                    aria-pressed={habit === option}
                    className={`rounded-full border px-3 py-1.5 text-xs font-semibold transition ${
                      habit === option
                        ? "border-mint bg-mint text-ink-950"
                        : "border-white/12 bg-white/[0.03] text-paper hover:border-white/30"
                    }`}
                  >
                    {option}
                  </button>
                ))}
              </div>
              <label className="mt-3 block">
                <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                  {t(lang, "habit_custom_label")}
                </span>
                <input
                  className="field"
                  value={habit}
                  maxLength={160}
                  placeholder={t(lang, "habit_placeholder")}
                  onChange={(e) => {
                    setHabit(e.target.value);
                    setTranslatedHabit(null);
                    setTranslateError(null);
                  }}
                  aria-label={t(lang, "habit_custom_label")}
                />
                <span className="mt-1 block text-right text-[11px] text-fog">
                  {habit.length}/160
                </span>
              </label>

              {canTranslate ? (
                <div className="mt-2">
                  <button
                    type="button"
                    className="btn btn-ghost px-3 py-1.5 text-xs text-amber"
                    onClick={() => void translateHabit()}
                  >
                    {t(lang, "habit_translate", { lang: LANGUAGE_LABELS[session.language] })}
                  </button>
                </div>
              ) : null}
              {translating ? (
                <p className="mt-1 text-xs text-mist">{t(lang, "habit_translating")}</p>
              ) : null}
              {translatedHabit ? (
                <div className="mt-2 rounded-xl border border-amber/30 bg-amber/[0.06] p-3 text-xs">
                  <p className="text-mist">{t(lang, "habit_translated", { text: translatedHabit })}</p>
                  <button
                    type="button"
                    className="btn btn-secondary mt-2 px-3 py-1 text-xs"
                    onClick={() => {
                      setHabit(translatedHabit);
                      setTranslatedHabit(null);
                    }}
                  >
                    {t(lang, "habit_use_translation")}
                  </button>
                </div>
              ) : null}
              {translateError ? (
                <p className="mt-1 text-xs text-signal-soft" role="alert">
                  {translateError}
                </p>
              ) : null}

              {saveError ? (
                <div className="mt-3">
                  <Banner tone="error">{saveError}</Banner>
                </div>
              ) : null}

              <div className="mt-4 flex flex-wrap items-center gap-3">
                <button
                  type="button"
                  className="btn btn-primary px-5 py-3 text-sm"
                  onClick={() => void savePlan()}
                  disabled={saving || !preview || !trimmedHabit}
                >
                  {saving ? <Spinner /> : <CheckIcon className="h-4 w-4" />}
                  {saving
                    ? t(lang, "saving_plan")
                    : savedPlan
                      ? t(lang, "update_plan")
                      : t(lang, "save_plan")}
                </button>
                {!preview ? (
                  <span className="text-xs text-fog">{t(lang, "save_hint_baseline")}</span>
                ) : !trimmedHabit ? (
                  <span className="text-xs text-fog">{t(lang, "save_hint_habit")}</span>
                ) : null}
              </div>

              {savedPlan ? (
                <div className="mt-4 rounded-2xl border border-mint/30 bg-mint/[0.06] p-4">
                  <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-mint">
                    {t(lang, "promise_title")}
                  </p>
                  <p className="mt-2 text-base font-semibold leading-snug">
                    “{savedPlan.result.habit}”
                  </p>
                  <p className="mt-1 text-sm text-mist">
                    {buildPromiseLine(session.language, savedPlan.result.habit)}
                  </p>
                  <div className="mt-3 flex flex-wrap items-center gap-2">
                    <button
                      type="button"
                      className="btn btn-secondary px-4 py-2 text-xs"
                      onClick={downloadCommitment}
                    >
                      <DownloadIcon className="h-3.5 w-3.5" />
                      {t(lang, "export_commitment")}
                    </button>
                    <span className="text-[11px] text-fog">
                      {baselineLabel} · {savedPlan.reductionPct}% ·{" "}
                      {formatPaise(savedPlan.result.monthly_savings_paise)}/mo
                    </span>
                  </div>
                  {planDirty ? (
                    <p className="mt-3 text-xs text-amber">{t(lang, "promise_changed")}</p>
                  ) : null}
                </div>
              ) : promiseLine ? (
                <p className="mt-4 text-sm text-mist">{promiseLine}</p>
              ) : null}
            </div>
          </section>

          {/* Privacy & session */}
          <section className="card p-5 sm:p-6" aria-labelledby="privacy-heading">
            <div className="flex items-start gap-3">
              <span className="grid h-10 w-10 shrink-0 place-items-center rounded-2xl border border-white/10 bg-white/[0.04] text-mist">
                <ShieldIcon className="h-5 w-5" />
              </span>
              <div className="min-w-0 flex-1">
                <h2 id="privacy-heading" className="text-base font-bold">
                  {t(lang, "privacy_title")}
                </h2>
                <p className="mt-1 text-sm leading-relaxed text-mist">{t(lang, "privacy_body")}</p>
                {deleteError ? (
                  <div className="mt-3">
                    <Banner tone="error">{deleteError}</Banner>
                  </div>
                ) : null}
                {!deleteConfirm ? (
                  <button
                    type="button"
                    className="btn btn-ghost mt-3 px-3 py-2 text-xs text-signal-soft"
                    onClick={() => setDeleteConfirm(true)}
                  >
                    <TrashIcon className="h-4 w-4" />
                    {t(lang, "delete_session")}
                  </button>
                ) : (
                  <div className="mt-3 rounded-2xl border border-signal/30 bg-signal/[0.06] p-4">
                    <p className="text-sm font-semibold">{t(lang, "delete_confirm_title")}</p>
                    <p className="mt-1 text-xs text-mist">{t(lang, "delete_confirm_body")}</p>
                    <div className="mt-3 flex flex-wrap gap-2">
                      <button
                        type="button"
                        className="btn btn-primary px-4 py-2 text-xs"
                        onClick={() => void deleteAndReset()}
                        disabled={deleting}
                      >
                        {deleting ? <Spinner /> : <TrashIcon className="h-4 w-4" />}
                        {deleting ? t(lang, "deleting") : t(lang, "delete_confirm_btn")}
                      </button>
                      <button
                        type="button"
                        className="btn btn-secondary px-4 py-2 text-xs"
                        onClick={() => setDeleteConfirm(false)}
                        disabled={deleting}
                      >
                        {t(lang, "cancel")}
                      </button>
                    </div>
                  </div>
                )}
              </div>
            </div>
          </section>
        </div>
      </div>

      {/* Export preview modal */}
      {exportPreview ? (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-ink-950/85 p-4 backdrop-blur-sm"
          role="dialog"
          aria-modal="true"
          aria-label={t(lang, "export_modal_title")}
        >
          <div className="card max-h-[92vh] w-full max-w-md overflow-auto p-5">
            <div className="flex items-start justify-between gap-3">
              <div>
                <h2 className="text-lg font-bold">{t(lang, "export_modal_title")}</h2>
                <p className="mt-1 text-xs text-mist">{t(lang, "export_modal_body")}</p>
              </div>
              <span className="grid h-9 w-9 shrink-0 place-items-center rounded-full border border-white/10 text-mist">
                <ReceiptIcon className="h-4 w-4" />
              </span>
            </div>
            <img
              src={exportPreview.dataUrl}
              alt="Redacted 2027 autopsy receipt preview"
              className="mt-4 w-full rounded-xl border border-white/10"
            />
            <div className="mt-4 flex flex-wrap gap-2">
              <button
                type="button"
                className="btn btn-primary flex-1 px-4 py-2.5 text-sm"
                onClick={confirmDownload}
              >
                <DownloadIcon className="h-4 w-4" />
                {t(lang, "export_confirm")}
              </button>
              <button
                type="button"
                className="btn btn-secondary px-4 py-2.5 text-sm"
                onClick={() => setExportPreview(null)}
              >
                {t(lang, "cancel")}
              </button>
            </div>
          </div>
        </div>
      ) : null}
    </div>
  );
}
