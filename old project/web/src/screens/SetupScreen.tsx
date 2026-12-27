import { useEffect, useMemo, useRef, useState } from "react";
import type { ChangeEvent, DragEvent } from "react";
import { ApiError, api, errorMessage, newRequestId } from "../api/client";
import type {
  CallReply,
  Classification,
  Direction,
  Language,
  ParseResponse,
  Persona,
  ProviderStatus,
  ReviewRequest,
  SampleSummary,
  StatementPeriod,
  Tone,
  TransactionItem,
} from "../api/types";
import { Banner, Spinner } from "../components/Banner";
import {
  ArrowRightIcon,
  CheckIcon,
  EditIcon,
  FileTextIcon,
  LockIcon,
  MicIcon,
  PhoneIcon,
  ShieldIcon,
  SparkIcon,
  UploadIcon,
} from "../components/Icons";
import { Stepper } from "../components/Stepper";
import {
  formatDateShort,
  formatPaise,
  formatPeriod,
  formatTimeLocal,
  isValidDateString,
  paiseToRupeeInput,
  parseRupeesToPaise,
} from "../lib/format";
import {
  DIRECTION_LABELS,
  LANGUAGE_HINTS,
  LANGUAGE_LABELS,
  PERSONA_LABELS,
  TONE_LABELS,
} from "../lib/i18n";
import { isEligibleTarget, suggestTargets } from "../lib/targets";
import { t } from "../lib/ui";
import type { SessionBase } from "../types";

interface DraftRow {
  id: string;
  merchant: string;
  amountRupees: string;
  dateLocal: string;
  timestamp: string | null;
  direction: Direction;
  classification: Classification;
  excluded: boolean;
}

const CLASSIFICATIONS: Classification[] = [
  "uncertain",
  "essential",
  "planned",
  "discretionary",
  "impulse",
];
const DIRECTIONS: Direction[] = ["debit", "credit", "refund", "transfer", "unknown"];
const TONES: Tone[] = ["gentle", "playful"];
const PERSONAS: Persona[] = ["future_you", "ca_uncle", "disappointed_dad"];

function toDraft(txn: TransactionItem): DraftRow {
  return {
    id: txn.id,
    merchant: txn.merchant,
    amountRupees: paiseToRupeeInput(txn.amount_paise),
    dateLocal: txn.date_local ?? "",
    timestamp: txn.timestamp,
    direction: txn.direction,
    classification: txn.classification,
    excluded: txn.excluded,
  };
}

function isEdited(d: DraftRow, orig: TransactionItem | undefined): boolean {
  if (!orig) return false;
  return (
    d.merchant.trim() !== orig.merchant ||
    parseRupeesToPaise(d.amountRupees) !== orig.amount_paise ||
    (d.dateLocal === "" ? null : d.dateLocal) !== orig.date_local ||
    d.direction !== orig.direction ||
    d.classification !== orig.classification ||
    d.excluded !== orig.excluded
  );
}

interface SetupScreenProps {
  lang: Language;
  onLangChange: (lang: Language) => void;
  availableLanguages: Language[];
  providers: ProviderStatus;
  resetNotice: string | null;
  onDismissResetNotice: () => void;
  onCallStarted: (session: SessionBase, reply: CallReply) => void;
  onNeutralSummary: (session: SessionBase) => void;
}

export function SetupScreen({
  lang,
  onLangChange,
  availableLanguages,
  providers,
  resetNotice,
  onDismissResetNotice,
  onCallStarted,
  onNeutralSummary,
}: SetupScreenProps) {
  const [samples, setSamples] = useState<SampleSummary[] | null>(null);
  const [samplesError, setSamplesError] = useState<string | null>(null);
  const [loadingSampleId, setLoadingSampleId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);

  const [sessionId, setSessionId] = useState<string | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [loadedSampleId, setLoadedSampleId] = useState<string | null>(null);
  const [statementPeriod, setStatementPeriod] = useState<StatementPeriod | null>(null);
  const [originals, setOriginals] = useState<Record<string, TransactionItem>>({});
  const [drafts, setDrafts] = useState<DraftRow[]>([]);
  const [reviewedTxns, setReviewedTxns] = useState<TransactionItem[]>([]);
  const [targets, setTargets] = useState<string[]>([]);
  const [reviewed, setReviewed] = useState(false);
  const [reviewing, setReviewing] = useState(false);
  const [extractionSource, setExtractionSource] = useState<string | null>(null);
  const [warnings, setWarnings] = useState<string[]>([]);

  const [language, setLanguage] = useState<Language>(lang);
  const [tone, setTone] = useState<Tone>("playful");
  const [persona, setPersona] = useState<Persona>("future_you");
  const [voiceMode, setVoiceMode] = useState<"preset" | "clone">("preset");
  const [hangupEnabled, setHangupEnabled] = useState(false);
  const [starting, setStarting] = useState(false);

  const [uploadFile, setUploadFile] = useState<File | null>(null);
  const [uploading, setUploading] = useState(false);
  const [dragOver, setDragOver] = useState(false);

  const [cloneConsent, setCloneConsent] = useState(false);
  const [cloneRecording, setCloneRecording] = useState(false);
  const [cloneSeconds, setCloneSeconds] = useState(0);
  const [cloneBlob, setCloneBlob] = useState<Blob | null>(null);
  const [cloneBusy, setCloneBusy] = useState(false);
  const [cloneMessage, setCloneMessage] = useState<string | null>(null);
  const [cloneError, setCloneError] = useState<string | null>(null);

  const reviewRef = useRef<HTMLDivElement>(null);
  const configRef = useRef<HTMLDivElement>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const cloneRecorderRef = useRef<MediaRecorder | null>(null);
  const cloneChunksRef = useRef<Blob[]>([]);
  const cloneTimerRef = useRef<number | null>(null);

  useEffect(() => {
    let cancelled = false;
    api
      .getSamples()
      .then((res) => {
        if (!cancelled) setSamples(res.samples);
      })
      .catch((err: unknown) => {
        if (!cancelled) setSamplesError(errorMessage(err));
      });
    return () => {
      cancelled = true;
    };
  }, []);

  // Keep the call language in sync when the header language changes.
  useEffect(() => {
    setLanguage(lang);
  }, [lang]);

  // Cleanup clone recording on unmount.
  useEffect(() => {
    return () => {
      const rec = cloneRecorderRef.current;
      if (rec && rec.state !== "inactive") rec.stop();
      if (cloneTimerRef.current !== null) window.clearInterval(cloneTimerRef.current);
    };
  }, []);

  const hasSession = sessionId !== null && token !== null;

  const rowErrors = useMemo(() => {
    const errors: Record<string, string> = {};
    for (const d of drafts) {
      if (parseRupeesToPaise(d.amountRupees) === null) errors[d.id] = t(lang, "err_amount");
      else if (d.merchant.trim().length === 0) errors[d.id] = t(lang, "err_merchant");
      else if (d.merchant.trim().length > 80) errors[d.id] = t(lang, "err_merchant_long");
      else if (d.dateLocal !== "" && !isValidDateString(d.dateLocal)) errors[d.id] = t(lang, "err_date");
    }
    return errors;
  }, [drafts, lang]);
  const hasRowErrors = Object.keys(rowErrors).length > 0;

  const selectedTotalPaise = useMemo(() => {
    let total = 0;
    for (const d of drafts) {
      if (!targets.includes(d.id)) continue;
      const paise = parseRupeesToPaise(d.amountRupees);
      if (paise !== null) total += paise;
    }
    return total;
  }, [drafts, targets]);

  function clearSessionState() {
    setSessionId(null);
    setToken(null);
    setLoadedSampleId(null);
    setStatementPeriod(null);
    setOriginals({});
    setDrafts([]);
    setReviewedTxns([]);
    setTargets([]);
    setReviewed(false);
    setError(null);
    setInfo(null);
    setExtractionSource(null);
    setWarnings([]);
    setVoiceMode("preset");
    setCloneBlob(null);
    setCloneMessage(null);
    setCloneError(null);
  }

  function applyParsed(res: ParseResponse) {
    setSessionId(res.session_id);
    setToken(res.session_token);
    setStatementPeriod(res.statement_period);
    const origMap: Record<string, TransactionItem> = {};
    for (const txn of res.transactions) origMap[txn.id] = txn;
    setOriginals(origMap);
    setDrafts(res.transactions.map(toDraft));
    setReviewedTxns([]);
    setTargets(suggestTargets(res.transactions));
    setReviewed(false);
    setError(null);
    setInfo(null);
    setExtractionSource(res.extraction_source ?? null);
    setWarnings(res.warnings ?? []);
    window.setTimeout(() => reviewRef.current?.scrollIntoView({ behavior: "smooth", block: "start" }), 80);
  }

  async function loadSample(sampleId: string) {
    setError(null);
    setInfo(null);
    setLoadingSampleId(sampleId);
    try {
      if (sessionId && token) {
        void api.deleteSession(sessionId, token).catch(() => undefined);
      }
      const res = await api.parseSample(sampleId);
      setLoadedSampleId(sampleId);
      applyParsed(res);
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setLoadingSampleId(null);
    }
  }

  function patchDraft(id: string, patch: Partial<DraftRow>) {
    setDrafts((prev) => prev.map((d) => (d.id === id ? { ...d, ...patch } : d)));
    if (patch.excluded === true || (patch.direction !== undefined && patch.direction !== "debit")) {
      setTargets((prev) => prev.filter((tid) => tid !== id));
    }
  }

  function changeDate(id: string, value: string) {
    setDrafts((prev) =>
      prev.map((d) => {
        if (d.id !== id) return d;
        if (value === "") return { ...d, dateLocal: "", timestamp: null };
        return { ...d, dateLocal: value, timestamp: d.timestamp ? `${value}${d.timestamp.slice(10)}` : null };
      }),
    );
  }

  function toggleTarget(id: string) {
    if (targets.includes(id)) {
      setTargets(targets.filter((tid) => tid !== id));
      return;
    }
    if (targets.length >= 3) {
      setInfo(t(lang, "err_max_targets"));
      return;
    }
    setInfo(null);
    setTargets([...targets, id]);
  }

  async function confirmReview() {
    if (!sessionId || !token) return;
    if (hasRowErrors) {
      setError(t(lang, "err_fix_rows"));
      return;
    }
    setReviewing(true);
    setError(null);
    try {
      const payload: ReviewRequest = {
        transactions: drafts.map((d) => ({
          id: d.id,
          amount_paise: parseRupeesToPaise(d.amountRupees) ?? 0,
          merchant: d.merchant.trim(),
          timestamp: d.timestamp,
          date_local: d.dateLocal === "" ? null : d.dateLocal,
          direction: d.direction,
          classification: d.classification,
          excluded: d.excluded,
        })),
        target_txn_ids: targets,
        statement_period: statementPeriod,
      };
      const res = await api.review(sessionId, token, payload);
      setDrafts(res.transactions.map(toDraft));
      setReviewedTxns(res.transactions);
      setTargets(res.target_txn_ids);
      setReviewed(true);
      setInfo(null);
      window.setTimeout(() => configRef.current?.scrollIntoView({ behavior: "smooth", block: "start" }), 80);
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setReviewing(false);
    }
  }

  async function startCall() {
    if (!sessionId || !token || !reviewed) return;
    if (targets.length === 0) {
      setInfo(t(lang, "err_select_target"));
      return;
    }
    setStarting(true);
    setError(null);
    try {
      if (voiceMode === "preset") {
        await api.setVoice(sessionId, token, persona);
      }
      const reply = await api.startCall(token, {
        session_id: sessionId,
        language,
        tone,
        request_id: newRequestId(),
        hangup_enabled: hangupEnabled,
      });
      onCallStarted(
        {
          sessionId,
          token,
          transactions: reviewedTxns,
          statementPeriod,
          targets,
          language,
          tone,
          persona,
          voiceMode,
          hangupEnabled,
        },
        reply,
      );
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setStarting(false);
    }
  }

  function showNeutralSummary() {
    if (!sessionId || !token || !reviewed) return;
    onNeutralSummary({
      sessionId,
      token,
      transactions: reviewedTxns,
      statementPeriod,
      targets: [],
      language,
      tone,
      persona,
      voiceMode: "preset",
      hangupEnabled: false,
    });
  }

  function handleFilePicked(file: File | null) {
    setError(null);
    setInfo(null);
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) {
      setError(t(lang, "upload_too_big"));
      return;
    }
    if (!["application/pdf", "image/png", "image/jpeg"].includes(file.type)) {
      setError(t(lang, "upload_bad_type"));
      return;
    }
    setUploadFile(file);
  }

  async function confirmUpload() {
    if (!uploadFile) return;
    setUploading(true);
    setError(null);
    try {
      const res = await api.parseUpload(uploadFile);
      setUploadFile(null);
      setLoadedSampleId(null);
      applyParsed(res);
    } catch (err) {
      const e = err instanceof ApiError ? err : null;
      if (e?.code === "PROVIDER_UNAVAILABLE") {
        setInfo(t(lang, "upload_unavailable"));
      } else if (e?.status === 413) {
        setError(t(lang, "upload_too_big"));
      } else if (e?.status === 415) {
        setError(t(lang, "upload_bad_type"));
      } else if (e?.status === 422) {
        setError(t(lang, "upload_unreadable"));
      } else if (e?.status === 429) {
        setError(t(lang, "upload_rate_limited"));
      } else {
        setError(errorMessage(err));
      }
    } finally {
      setUploading(false);
    }
  }

  function onDrop(e: DragEvent<HTMLDivElement>) {
    e.preventDefault();
    setDragOver(false);
    const file = e.dataTransfer.files?.[0] ?? null;
    handleFilePicked(file);
  }

  function onFileInput(e: ChangeEvent<HTMLInputElement>) {
    handleFilePicked(e.target.files?.[0] ?? null);
    e.target.value = "";
  }

  function chooseLanguage(next: Language) {
    setLanguage(next);
    onLangChange(next);
  }

  function choosePersona(next: Persona) {
    setPersona(next);
    if (voiceMode === "clone") {
      setVoiceMode("preset");
      setCloneMessage(null);
      if (sessionId && token) {
        void api.setVoice(sessionId, token, next).catch(() => undefined);
      }
    }
  }

  async function startCloneRecording() {
    if (!cloneConsent) {
      setCloneError(t(lang, "clone_consent_required"));
      return;
    }
    setCloneError(null);
    setCloneMessage(null);
    setCloneBlob(null);
    if (
      typeof navigator === "undefined" ||
      !navigator.mediaDevices?.getUserMedia ||
      typeof MediaRecorder === "undefined"
    ) {
      setCloneError(t(lang, "call_mic_unsupported"));
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const preferred =
        ["audio/webm", "audio/mp4", "audio/ogg"].find((m) => MediaRecorder.isTypeSupported(m)) ?? "";
      const rec = preferred
        ? new MediaRecorder(stream, { mimeType: preferred })
        : new MediaRecorder(stream);
      cloneChunksRef.current = [];
      rec.ondataavailable = (e) => {
        if (e.data.size > 0) cloneChunksRef.current.push(e.data);
      };
      rec.onstop = () => {
        stream.getTracks().forEach((tr) => tr.stop());
        const blob = new Blob(cloneChunksRef.current, {
          type: rec.mimeType || preferred || "audio/webm",
        });
        setCloneBlob(blob);
        setCloneMessage(`${Math.max(1, Math.round(blob.size / 1024))} KB`);
      };
      cloneRecorderRef.current = rec;
      rec.start();
      setCloneRecording(true);
      setCloneSeconds(0);
      cloneTimerRef.current = window.setInterval(() => {
        setCloneSeconds((s) => {
          const next = s + 1;
          if (next >= 10) stopCloneRecording();
          return next;
        });
      }, 1000);
    } catch {
      setCloneError(t(lang, "call_mic_denied"));
    }
  }

  function stopCloneRecording() {
    const rec = cloneRecorderRef.current;
    if (rec && rec.state !== "inactive") rec.stop();
    cloneRecorderRef.current = null;
    if (cloneTimerRef.current !== null) {
      window.clearInterval(cloneTimerRef.current);
      cloneTimerRef.current = null;
    }
    setCloneRecording(false);
  }

  async function createClone() {
    if (!sessionId || !token || !cloneBlob) return;
    setCloneBusy(true);
    setCloneError(null);
    try {
      const res = await api.cloneVoice(sessionId, token, cloneBlob, "v1");
      setVoiceMode(res.voice_mode === "clone" ? "clone" : "preset");
      setCloneMessage(t(lang, "clone_ready"));
      setCloneBlob(null);
    } catch (err) {
      const e = err instanceof ApiError ? err : null;
      if (e?.code === "CLONE_UNAVAILABLE") setCloneError(t(lang, "clone_unavailable"));
      else if (e?.code === "CLONE_REJECTED") setCloneError(t(lang, "clone_rejected"));
      else setCloneError(errorMessage(err));
    } finally {
      setCloneBusy(false);
    }
  }

  const step: 1 | 2 | 3 = !hasSession ? 1 : reviewed ? 3 : 2;

  return (
    <div className="mx-auto w-full max-w-6xl px-5 pb-24 sm:px-8">
      {resetNotice ? (
        <div className="mb-4">
          <Banner tone="info" onRetry={onDismissResetNotice} retryLabel="OK">
            {resetNotice}
          </Banner>
        </div>
      ) : null}

      {/* Hero */}
      <section className="relative overflow-hidden pt-6 pb-10 sm:pt-10 sm:pb-14">
        <div className="max-w-3xl">
          <p className="mb-4 inline-flex items-center gap-2 text-[11px] font-semibold uppercase tracking-[0.24em] text-signal-soft">
            <span className="h-1.5 w-1.5 rounded-full bg-signal" />
            {t(lang, "hero_eyebrow")}
          </p>
          <h1 className="text-[2.6rem] font-bold leading-[0.98] tracking-[-0.04em] sm:text-6xl lg:text-7xl">
            {t(lang, "hero_title_1")}
            <br />
            <span className="text-signal">{t(lang, "hero_title_2")}</span>
          </h1>
          <p className="mt-5 max-w-2xl text-base leading-relaxed text-mist sm:text-lg">
            {t(lang, "hero_sub")}
          </p>
          <div className="mt-6 flex flex-wrap gap-2 text-xs text-mist">
            {(["trust_no_signup", "trust_no_bank", "trust_no_call", "trust_expire"] as const).map((key) => (
              <span
                key={key}
                className="inline-flex items-center gap-1.5 rounded-full border border-white/10 bg-white/[0.03] px-3 py-1.5"
              >
                <CheckIcon className="h-3.5 w-3.5 text-mint" />
                {t(lang, key)}
              </span>
            ))}
          </div>
        </div>
      </section>

      <div className="mb-8">
        <Stepper current={step} lang={lang} />
      </div>

      {error ? (
        <div className="mb-6">
          <Banner tone="error">{error}</Banner>
        </div>
      ) : null}
      {info ? (
        <div className="mb-6">
          <Banner tone="info">{info}</Banner>
        </div>
      ) : null}

      {/* Step 1 — choose a statement */}
      <section aria-labelledby="step-sample" className="scroll-mt-6">
        <div className="mb-4 flex items-end justify-between gap-4">
          <div>
            <h2 id="step-sample" className="text-xl font-bold tracking-tight sm:text-2xl">
              <span className="mr-2 font-mono text-sm text-signal">01</span>
              {t(lang, "s1_title")}
            </h2>
            <p className="mt-1 text-sm text-mist">{t(lang, "s1_sub")}</p>
          </div>
        </div>

        {samplesError ? (
          <Banner tone="error" onRetry={() => window.location.reload()}>
            {t(lang, "samples_error", { msg: samplesError })}
          </Banner>
        ) : null}

        <div className="grid gap-4 md:grid-cols-2">
          {samples === null && !samplesError
            ? [0, 1].map((i) => (
                <div key={i} className="card h-44 animate-pulse bg-ink-900/60" aria-hidden="true" />
              ))
            : null}
          {samples?.map((sample, index) => {
            const loading = loadingSampleId === sample.id;
            const active = loadedSampleId === sample.id;
            return (
              <button
                key={sample.id}
                type="button"
                onClick={() => void loadSample(sample.id)}
                disabled={loadingSampleId !== null}
                aria-pressed={active}
                className={`card group relative overflow-hidden p-5 text-left transition hover:border-signal/50 hover:bg-ink-850 disabled:cursor-wait sm:p-6 ${
                  active ? "border-signal/60 ring-1 ring-signal/30" : ""
                }`}
              >
                <div className="flex items-start justify-between gap-4">
                  <div>
                    <div className="mb-2 flex items-center gap-2">
                      <span className="font-mono text-xs text-fog">0{index + 1}</span>
                      <span className="badge border-amber/25 text-amber">{t(lang, "sample_synthetic")}</span>
                    </div>
                    <h3 className="text-xl font-bold tracking-tight sm:text-2xl">{sample.label}</h3>
                    <p className="mt-2 max-w-md text-sm leading-relaxed text-mist">{sample.description}</p>
                  </div>
                  <span className="grid h-11 w-11 shrink-0 place-items-center rounded-full border border-white/10 bg-white/[0.04] text-paper transition group-hover:border-signal group-hover:bg-signal group-hover:text-ink-950">
                    {loading ? <Spinner /> : <ArrowRightIcon className="h-5 w-5" />}
                  </span>
                </div>
                <div className="mt-5 flex flex-wrap gap-2 text-[11px] font-semibold uppercase tracking-wider text-fog">
                  <span className="rounded-md bg-white/[0.04] px-2 py-1">
                    {t(lang, "sample_txns", { n: sample.id === "hostel_late_night" ? 22 : 25 })}
                  </span>
                  <span className="rounded-md bg-white/[0.04] px-2 py-1">{t(lang, "sample_period")}</span>
                  <span className="rounded-md bg-white/[0.04] px-2 py-1">{t(lang, "sample_inr")}</span>
                </div>
              </button>
            );
          })}
        </div>

        {/* Upload zone */}
        <div className="mt-4">
          <div
            onDragOver={(e) => {
              e.preventDefault();
              setDragOver(true);
            }}
            onDragLeave={() => setDragOver(false)}
            onDrop={onDrop}
            className={`card flex flex-col items-start gap-4 border-dashed p-5 transition sm:flex-row sm:items-center sm:justify-between sm:p-6 ${
              dragOver ? "border-amber/60 bg-amber/[0.06]" : ""
            }`}
          >
            <div className="flex items-start gap-4">
              <span className="grid h-11 w-11 shrink-0 place-items-center rounded-2xl border border-white/10 bg-white/[0.04] text-mist">
                <UploadIcon className="h-5 w-5" />
              </span>
              <div>
                <h3 className="text-base font-semibold">{t(lang, "upload_title")}</h3>
                <p className="mt-1 max-w-xl text-sm text-mist">{t(lang, "upload_sub")}</p>
              </div>
            </div>
            <div className="flex shrink-0 items-center gap-2">
              <input
                ref={fileInputRef}
                type="file"
                accept="application/pdf,image/png,image/jpeg"
                className="sr-only"
                onChange={onFileInput}
                aria-label={t(lang, "upload_choose")}
              />
              <button
                type="button"
                className="btn btn-secondary px-4 py-2 text-sm"
                onClick={() => fileInputRef.current?.click()}
                disabled={uploading}
              >
                <FileTextIcon className="h-4 w-4" />
                {t(lang, "upload_choose")}
              </button>
            </div>
          </div>

          {uploadFile ? (
            <div className="card mt-3 border-amber/30 bg-amber/[0.05] p-5">
              <div className="flex items-start gap-3">
                <ShieldIcon className="mt-0.5 h-5 w-5 shrink-0 text-amber" />
                <div className="min-w-0 flex-1">
                  <h4 className="text-sm font-semibold text-amber">{t(lang, "upload_notice_title")}</h4>
                  <p className="mt-1 text-sm leading-relaxed text-mist">
                    {t(lang, "upload_notice_body", {
                      name: uploadFile.name,
                      kb: Math.max(1, Math.round(uploadFile.size / 1024)),
                    })}
                  </p>
                  <div className="mt-3 flex flex-wrap gap-2">
                    <button
                      type="button"
                      className="btn btn-primary px-4 py-2 text-sm"
                      onClick={() => void confirmUpload()}
                      disabled={uploading}
                    >
                      {uploading ? <Spinner /> : <UploadIcon className="h-4 w-4" />}
                      {uploading ? t(lang, "upload_uploading") : t(lang, "upload_confirm")}
                    </button>
                    <button
                      type="button"
                      className="btn btn-ghost px-4 py-2 text-sm"
                      onClick={() => setUploadFile(null)}
                      disabled={uploading}
                    >
                      {t(lang, "cancel")}
                    </button>
                  </div>
                </div>
              </div>
            </div>
          ) : null}
        </div>
      </section>

      {/* Step 2 — review & correct */}
      {hasSession ? (
        <section ref={reviewRef} aria-labelledby="step-review" className="mt-14 scroll-mt-6">
          <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
            <div>
              <h2 id="step-review" className="text-xl font-bold tracking-tight sm:text-2xl">
                <span className="mr-2 font-mono text-sm text-signal">02</span>
                {t(lang, "s2_title")}
              </h2>
              <p className="mt-1 max-w-2xl text-sm text-mist">{t(lang, "s2_sub")}</p>
            </div>
            <div className="flex flex-wrap gap-2 text-xs">
              <span className="rounded-full border border-white/10 bg-white/[0.03] px-3 py-1.5 text-mist">
                {t(lang, "period_label", { period: formatPeriod(statementPeriod) })}
              </span>
              <span className="rounded-full border border-white/10 bg-white/[0.03] px-3 py-1.5 text-mist">
                {t(lang, "selected_label", { n: targets.length, amount: formatPaise(selectedTotalPaise) })}
              </span>
            </div>
          </div>

          {extractionSource === "sarvam-vision" ? (
            <div className="mb-3">
              <Banner tone="info">{t(lang, "extracted_banner")}</Banner>
            </div>
          ) : null}
          {warnings.length > 0 && extractionSource === "sarvam-vision" ? (
            <ul className="mb-3 space-y-1 rounded-2xl border border-white/10 bg-white/[0.02] px-4 py-3 text-xs text-mist">
              {warnings.map((w) => (
                <li key={w}>• {w}</li>
              ))}
            </ul>
          ) : null}

          <div className="mb-3 flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-white/10 bg-white/[0.02] px-4 py-3 text-xs text-mist">
            <span className="inline-flex items-center gap-2">
              <SparkIcon className="h-4 w-4 text-amber" />
              {t(lang, "suggested_hint")}
            </span>
            <span className="inline-flex items-center gap-2">
              <LockIcon className="h-3.5 w-3.5" />
              {t(lang, "not_counted_hint")}
            </span>
          </div>

          <div className="space-y-3">
            {drafts.map((d) => {
              const orig = originals[d.id];
              const eligible = isEligibleTarget(d);
              const selected = targets.includes(d.id);
              const suggested = orig ? suggestTargets(Object.values(originals)).includes(d.id) : false;
              const edited = isEdited(d, orig);
              const rowError = rowErrors[d.id];
              const time = formatTimeLocal(d.timestamp);
              return (
                <div
                  key={d.id}
                  className={`card p-4 transition sm:p-5 ${
                    selected ? "border-amber/50 bg-amber/[0.04]" : ""
                  } ${d.excluded ? "opacity-60" : ""}`}
                >
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <label
                      className={`inline-flex items-center gap-2 text-sm font-semibold ${
                        eligible ? "cursor-pointer" : "cursor-not-allowed text-fog"
                      }`}
                    >
                      <input
                        type="checkbox"
                        className="h-4 w-4 accent-amber"
                        checked={selected}
                        disabled={!eligible || reviewed}
                        onChange={() => toggleTarget(d.id)}
                        aria-label={`${t(lang, "discuss")} ${d.merchant || d.id}`}
                      />
                      {t(lang, "discuss")}
                    </label>
                    <div className="flex flex-wrap items-center gap-2">
                      {suggested && eligible ? (
                        <span className="badge border-amber/30 text-amber">{t(lang, "badge_suggested")}</span>
                      ) : null}
                      {edited ? (
                        <span className="badge border-signal/30 text-signal-soft">{t(lang, "badge_edited")}</span>
                      ) : null}
                      {!eligible ? (
                        <span className="badge border-white/10 text-fog">
                          {d.excluded
                            ? t(lang, "badge_excluded")
                            : t(lang, "badge_not_counted", { direction: DIRECTION_LABELS[d.direction] })}
                        </span>
                      ) : null}
                      <span className="font-mono text-[11px] text-fog">{d.id}</span>
                    </div>
                  </div>

                  <div className="mt-3 grid grid-cols-2 gap-3 sm:grid-cols-12">
                    <label className="col-span-2 sm:col-span-4">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "field_merchant")}
                      </span>
                      <input
                        className="field"
                        value={d.merchant}
                        disabled={reviewed}
                        maxLength={80}
                        onChange={(e) => patchDraft(d.id, { merchant: e.target.value })}
                        aria-invalid={rowError ? true : undefined}
                      />
                    </label>
                    <label className="sm:col-span-2">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "field_amount")}
                      </span>
                      <input
                        className="field font-mono"
                        value={d.amountRupees}
                        disabled={reviewed}
                        inputMode="decimal"
                        onChange={(e) => patchDraft(d.id, { amountRupees: e.target.value })}
                        aria-invalid={rowError ? true : undefined}
                      />
                    </label>
                    <label className="sm:col-span-2">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "field_date")}
                      </span>
                      <input
                        type="date"
                        className="field"
                        value={d.dateLocal}
                        disabled={reviewed}
                        onChange={(e) => changeDate(d.id, e.target.value)}
                      />
                    </label>
                    <label className="sm:col-span-2">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "field_direction")}
                      </span>
                      <select
                        className="field"
                        value={d.direction}
                        disabled={reviewed}
                        onChange={(e) => patchDraft(d.id, { direction: e.target.value as Direction })}
                      >
                        {DIRECTIONS.map((dir) => (
                          <option key={dir} value={dir}>
                            {DIRECTION_LABELS[dir]}
                          </option>
                        ))}
                      </select>
                    </label>
                    <label className="sm:col-span-2">
                      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-wider text-fog">
                        {t(lang, "field_classification")}
                      </span>
                      <select
                        className="field"
                        value={d.classification}
                        disabled={reviewed}
                        onChange={(e) =>
                          patchDraft(d.id, { classification: e.target.value as Classification })
                        }
                      >
                        {CLASSIFICATIONS.map((c) => (
                          <option key={c} value={c}>
                            {c === "uncertain" ? "Uncertain" : c.charAt(0).toUpperCase() + c.slice(1)}
                          </option>
                        ))}
                      </select>
                    </label>
                  </div>

                  <div className="mt-3 flex flex-wrap items-center justify-between gap-3">
                    <span className="text-xs text-fog">
                      {time ? t(lang, "time_local", { time }) : t(lang, "time_missing")}
                      {d.dateLocal ? ` · ${formatDateShort(d.dateLocal)}` : ""}
                    </span>
                    <label className="inline-flex cursor-pointer items-center gap-2 text-xs text-mist">
                      <input
                        type="checkbox"
                        className="h-4 w-4 accent-signal"
                        checked={d.excluded}
                        disabled={reviewed}
                        onChange={(e) => patchDraft(d.id, { excluded: e.target.checked })}
                      />
                      {t(lang, "exclude_totals")}
                    </label>
                  </div>
                  {rowError ? (
                    <p className="mt-2 text-xs font-medium text-signal-soft" role="alert">
                      {rowError}
                    </p>
                  ) : null}
                </div>
              );
            })}
          </div>

          <div className="mt-5 flex flex-wrap items-center gap-3">
            {!reviewed ? (
              <button
                type="button"
                className="btn btn-primary px-6 py-3 text-sm"
                onClick={() => void confirmReview()}
                disabled={reviewing || hasRowErrors}
              >
                {reviewing ? <Spinner /> : <CheckIcon className="h-4 w-4" />}
                {reviewing ? t(lang, "confirming") : t(lang, "confirm_review")}
              </button>
            ) : (
              <button
                type="button"
                className="btn btn-secondary px-5 py-3 text-sm"
                onClick={() => setReviewed(false)}
              >
                <EditIcon className="h-4 w-4" />
                {t(lang, "edit_review")}
              </button>
            )}
            {reviewed ? (
              <span className="inline-flex items-center gap-2 text-sm text-mint">
                <CheckIcon className="h-4 w-4" />
                {t(lang, "review_confirmed", { rows: drafts.length, targets: targets.length })}
              </span>
            ) : (
              <span className="text-xs text-fog">{t(lang, "confirm_hint")}</span>
            )}
          </div>
        </section>
      ) : null}

      {/* Step 3 — call setup */}
      {hasSession && reviewed ? (
        <section ref={configRef} aria-labelledby="step-call" className="mt-14 scroll-mt-6">
          <div className="mb-4">
            <h2 id="step-call" className="text-xl font-bold tracking-tight sm:text-2xl">
              <span className="mr-2 font-mono text-sm text-signal">03</span>
              {t(lang, "s3_title")}
            </h2>
            <p className="mt-1 max-w-2xl text-sm text-mist">{t(lang, "s3_sub")}</p>
          </div>

          <div className="grid gap-4 lg:grid-cols-3">
            <div className="card p-5">
              <h3 className="text-sm font-semibold uppercase tracking-wider text-mist">
                {t(lang, "label_language")}
              </h3>
              <div className="mt-3 flex flex-wrap gap-2">
                {availableLanguages.map((l) => (
                  <button
                    key={l}
                    type="button"
                    onClick={() => chooseLanguage(l)}
                    aria-pressed={language === l}
                    className={`rounded-full border px-4 py-2 text-sm font-semibold transition ${
                      language === l
                        ? "border-signal bg-signal text-ink-950"
                        : "border-white/12 bg-white/[0.03] text-paper hover:border-white/30"
                    }`}
                  >
                    {LANGUAGE_LABELS[l]}
                  </button>
                ))}
                {!availableLanguages.includes("tamil") ? (
                  <button
                    type="button"
                    disabled
                    title="Tamil is conditional on end-to-end provider tests and is not enabled in this build."
                    className="cursor-not-allowed rounded-full border border-white/10 px-4 py-2 text-sm font-semibold text-fog"
                  >
                    {t(lang, "tamil_conditional")}
                  </button>
                ) : null}
              </div>
              <p className="mt-3 text-xs text-fog">{LANGUAGE_HINTS[language]}</p>
            </div>

            <div className="card p-5">
              <h3 className="text-sm font-semibold uppercase tracking-wider text-mist">
                {t(lang, "label_tone")}
              </h3>
              <div className="mt-3 grid gap-2">
                {TONES.map((tn) => (
                  <button
                    key={tn}
                    type="button"
                    onClick={() => setTone(tn)}
                    aria-pressed={tone === tn}
                    className={`rounded-xl border px-4 py-3 text-left transition ${
                      tone === tn
                        ? "border-amber/60 bg-amber/[0.08]"
                        : "border-white/10 bg-white/[0.02] hover:border-white/25"
                    }`}
                  >
                    <span className="block text-sm font-semibold">{TONE_LABELS[tn].label}</span>
                    <span className="mt-0.5 block text-xs text-mist">{TONE_LABELS[tn].hint}</span>
                  </button>
                ))}
              </div>
            </div>

            <div className="card p-5">
              <h3 className="text-sm font-semibold uppercase tracking-wider text-mist">
                {t(lang, "label_voice")}
              </h3>
              <div className="mt-3 grid gap-2">
                {PERSONAS.map((p) => (
                  <button
                    key={p}
                    type="button"
                    onClick={() => choosePersona(p)}
                    aria-pressed={voiceMode === "preset" && persona === p}
                    className={`rounded-xl border px-4 py-3 text-left transition ${
                      voiceMode === "preset" && persona === p
                        ? "border-mint/50 bg-mint/[0.07]"
                        : "border-white/10 bg-white/[0.02] hover:border-white/25"
                    }`}
                  >
                    <span className="block text-sm font-semibold">{PERSONA_LABELS[p].label}</span>
                    <span className="mt-0.5 block text-xs text-mist">{PERSONA_LABELS[p].hint}</span>
                  </button>
                ))}

                {/* F03 — self-clone (consent-gated, conditional on provider flag) */}
                <div className="rounded-xl border border-dashed border-white/10 px-4 py-3 text-xs text-fog">
                  <span className="font-semibold text-mist">{t(lang, "clone_title")}</span>
                  {!providers.clone ? (
                    <p className="mt-1">{t(lang, "clone_disabled")}</p>
                  ) : (
                    <div className="mt-2 space-y-2">
                      <label className="flex cursor-pointer items-start gap-2 text-mist">
                        <input
                          type="checkbox"
                          className="mt-0.5 h-3.5 w-3.5 accent-mint"
                          checked={cloneConsent}
                          onChange={(e) => setCloneConsent(e.target.checked)}
                          disabled={cloneRecording || cloneBusy}
                        />
                        <span>{t(lang, "clone_consent")}</span>
                      </label>
                      <div className="flex flex-wrap items-center gap-2">
                        {!cloneRecording ? (
                          <button
                            type="button"
                            className="btn btn-secondary px-3 py-1.5 text-xs"
                            onClick={() => void startCloneRecording()}
                            disabled={cloneBusy}
                          >
                            <MicIcon className="h-3.5 w-3.5" />
                            {t(lang, "clone_record")}
                          </button>
                        ) : (
                          <button
                            type="button"
                            className="btn btn-primary px-3 py-1.5 text-xs"
                            onClick={stopCloneRecording}
                          >
                            {t(lang, "clone_recording", { t: `0:${String(cloneSeconds).padStart(2, "0")}` })} ·{" "}
                            {t(lang, "clone_stop")}
                          </button>
                        )}
                        {cloneBlob && !cloneRecording ? (
                          <button
                            type="button"
                            className="btn btn-primary px-3 py-1.5 text-xs"
                            onClick={() => void createClone()}
                            disabled={cloneBusy}
                          >
                            {cloneBusy ? <Spinner className="h-3.5 w-3.5" /> : <CheckIcon className="h-3.5 w-3.5" />}
                            {t(lang, "clone_upload")}
                          </button>
                        ) : null}
                      </div>
                      {voiceMode === "clone" ? (
                        <p className="text-mint">{t(lang, "clone_ready")}</p>
                      ) : null}
                      {cloneMessage && voiceMode !== "clone" ? <p className="text-mist">{cloneMessage}</p> : null}
                      {cloneError ? (
                        <p className="text-signal-soft" role="alert">
                          {cloneError}
                        </p>
                      ) : null}
                    </div>
                  )}
                </div>
              </div>
            </div>
          </div>

          {/* Optional dramatic hang-up (default off) */}
          <div className="mt-4 rounded-2xl border border-white/10 bg-white/[0.02] px-4 py-3">
            <label className="flex cursor-pointer items-start gap-3 text-sm">
              <input
                type="checkbox"
                className="mt-0.5 h-4 w-4 accent-signal"
                checked={hangupEnabled}
                onChange={(e) => setHangupEnabled(e.target.checked)}
              />
              <span>
                <span className="block font-semibold">{t(lang, "hangup_label")}</span>
                <span className="mt-0.5 block text-xs text-mist">{t(lang, "hangup_hint")}</span>
              </span>
            </label>
          </div>

          <div className="mt-6 flex flex-col items-start gap-4 rounded-3xl border border-signal/25 bg-gradient-to-br from-signal/[0.12] to-transparent p-5 sm:flex-row sm:items-center sm:justify-between sm:p-6">
            <div>
              <p className="text-lg font-bold tracking-tight sm:text-xl">
                {targets.length > 0
                  ? targets.length === 1
                    ? t(lang, "cta_ready_one")
                    : t(lang, "cta_ready", { n: targets.length })
                  : t(lang, "cta_none")}
              </p>
              <p className="mt-1 max-w-xl text-sm text-mist">
                {targets.length > 0 ? t(lang, "cta_ready_sub") : t(lang, "cta_none_sub")}
              </p>
              <p className="mt-2 text-xs text-fog">{t(lang, "cta_fictional")}</p>
            </div>
            <div className="flex w-full flex-col gap-2 sm:w-auto">
              {targets.length > 0 ? (
                <button
                  type="button"
                  className="btn btn-primary w-full px-6 py-3.5 text-base sm:w-auto"
                  onClick={() => void startCall()}
                  disabled={starting}
                >
                  {starting ? <Spinner /> : <PhoneIcon className="h-5 w-5" />}
                  {starting ? t(lang, "cta_connecting") : t(lang, "cta_start")}
                </button>
              ) : (
                <button
                  type="button"
                  className="btn btn-primary w-full px-6 py-3.5 text-base sm:w-auto"
                  onClick={showNeutralSummary}
                >
                  <FileTextIcon className="h-5 w-5" />
                  {t(lang, "cta_neutral")}
                </button>
              )}
              {targets.length > 0 ? (
                <button
                  type="button"
                  className="btn btn-ghost w-full px-4 py-2 text-xs sm:w-auto"
                  onClick={showNeutralSummary}
                >
                  {t(lang, "cta_skip_call")}
                </button>
              ) : null}
            </div>
          </div>
        </section>
      ) : null}

      {hasSession && !reviewed ? (
        <p className="mt-8 text-center text-xs text-fog">{t(lang, "unlock_hint")}</p>
      ) : null}

      {hasSession ? (
        <div className="mt-10 flex justify-center">
          <button
            type="button"
            className="btn btn-ghost px-4 py-2 text-xs"
            onClick={() => {
              if (sessionId && token) void api.deleteSession(sessionId, token).catch(() => undefined);
              clearSessionState();
            }}
          >
            {t(lang, "discard")}
          </button>
        </div>
      ) : null}
    </div>
  );
}
