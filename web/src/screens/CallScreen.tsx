import { useEffect, useRef, useState } from "react";
import { ApiError, api, errorMessage, newRequestId } from "../api/client";
import type {
  Assessment,
  AudioPayload,
  CallReply,
  Classification,
  Language,
  TransactionItem,
  TurnResponse,
} from "../api/types";
import { Banner, Spinner } from "../components/Banner";
import {
  ArrowRightIcon,
  MicIcon,
  PhoneIcon,
  PhoneOffIcon,
  PlayIcon,
  ReceiptIcon,
  SkipIcon,
  VolumeIcon,
  VolumeXIcon,
} from "../components/Icons";
import { formatDateShort, formatDuration, formatPaise, formatTimeLocal } from "../lib/format";
import { CLASSIFICATION_HINTS, CLASSIFICATION_LABELS } from "../lib/i18n";
import { t } from "../lib/ui";
import type { ActiveCallSession } from "../types";

const CLASSIFICATIONS: Classification[] = [
  "essential",
  "planned",
  "discretionary",
  "impulse",
  "uncertain",
];

type EndedReason = "completed" | "user_ended" | "declined" | "hung_up";

interface MeterState {
  assessment: Assessment;
  userClassification: Classification | null;
  txnId: string;
  updatedTotals: { d: number; i: number } | null;
}

interface CallScreenProps {
  session: ActiveCallSession;
  lang: Language;
  onCallEnded: (reason: EndedReason) => void;
}

export function CallScreen({ session, lang, onCallEnded }: CallScreenProps) {
  const [phase, setPhase] = useState<"incoming" | "active" | "ended">("incoming");
  const [reply, setReply] = useState<CallReply>(session.initialReply);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [meter, setMeter] = useState<MeterState | null>(null);
  const [overrideOpen, setOverrideOpen] = useState(false);
  const [overrideBusy, setOverrideBusy] = useState(false);
  const [overrideError, setOverrideError] = useState<string | null>(null);
  const [txns, setTxns] = useState<TransactionItem[]>(session.transactions);
  const [text, setText] = useState("");
  const [classification, setClassification] = useState<Classification | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [muted, setMuted] = useState(false);
  const [demoVoice, setDemoVoice] = useState(false);
  const [micConsent, setMicConsent] = useState(false);
  const [recording, setRecording] = useState(false);
  const [recordSeconds, setRecordSeconds] = useState(0);
  const [transcribing, setTranscribing] = useState(false);
  const [micMessage, setMicMessage] = useState<string | null>(null);
  const [endedReason, setEndedReason] = useState<EndedReason | null>(null);
  const [hungUp, setHungUp] = useState(false);
  const [closingLine, setClosingLine] = useState("");
  const [strikes, setStrikes] = useState(0);
  const [elapsed, setElapsed] = useState(0);

  const pendingRequestId = useRef<string | null>(null);
  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const recordTimerRef = useRef<number | null>(null);
  const recordStartRef = useRef(0);
  const recordingRequestedRef = useRef(false);
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const textareaRef = useRef<HTMLTextAreaElement>(null);

  const activeTxn = txns.find((tx) => tx.id === reply.active_txn_id) ?? null;

  // Call duration timer.
  useEffect(() => {
    if (phase !== "active") return;
    const id = window.setInterval(() => setElapsed((s) => s + 1), 1000);
    return () => window.clearInterval(id);
  }, [phase]);

  // Cleanup on unmount: stop recording, speech and audio.
  useEffect(() => {
    return () => {
      recordingRequestedRef.current = false;
      const rec = mediaRecorderRef.current;
      if (rec && rec.state !== "inactive") rec.stop();
      if (recordTimerRef.current !== null) window.clearInterval(recordTimerRef.current);
      if (typeof window !== "undefined" && "speechSynthesis" in window) window.speechSynthesis.cancel();
      if (audioRef.current) {
        audioRef.current.pause();
        audioRef.current = null;
      }
    };
  }, []);

  function stopSpeech() {
    if (typeof window !== "undefined" && "speechSynthesis" in window) window.speechSynthesis.cancel();
  }

  function stopAudio() {
    if (audioRef.current) {
      audioRef.current.pause();
      audioRef.current = null;
    }
  }

  function speakNow(value: string) {
    if (muted) return;
    if (typeof window === "undefined" || !("speechSynthesis" in window)) return;
    const utterance = new SpeechSynthesisUtterance(value);
    utterance.lang =
      session.language === "english"
        ? "en-IN"
        : session.language === "telugu"
          ? "te-IN"
          : session.language === "tamil"
            ? "ta-IN"
            : "hi-IN";
    utterance.rate = 0.95;
    utterance.pitch = 0.9;
    window.speechSynthesis.speak(utterance);
  }

  function playAudio(audio: AudioPayload): Promise<void> {
    return new Promise((resolve) => {
      if (muted) {
        resolve();
        return;
      }
      try {
        const binary = atob(audio.base64);
        const bytes = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
        const blob = new Blob([bytes], { type: audio.mime });
        const url = URL.createObjectURL(blob);
        const el = new Audio(url);
        audioRef.current = el;
        const finish = () => {
          URL.revokeObjectURL(url);
          if (audioRef.current === el) audioRef.current = null;
          resolve();
        };
        el.onended = finish;
        el.onerror = finish;
        void el.play().catch(finish);
      } catch {
        resolve();
      }
    });
  }

  async function playSequence(audios: Array<AudioPayload | null>) {
    for (const audio of audios) {
      if (audio) await playAudio(audio);
    }
  }

  function handleTurnResponse(res: TurnResponse, action: "respond" | "skip" | "end") {
    if (action === "respond" && classification) {
      const chosen = classification;
      setTxns((prev) =>
        prev.map((tx) =>
          tx.id === reply.active_txn_id
            ? {
                ...tx,
                classification: chosen,
                source: { ...tx.source, origin: "user_corrected" },
              }
            : tx,
        ),
      );
    }
    setFeedback(res.reply_text);
    setStrikes(res.strikes_total);
    setOverrideOpen(false);
    setOverrideError(null);
    if (res.user_classification) {
      setMeter({
        assessment: res.assessment,
        userClassification: res.user_classification,
        txnId: reply.active_txn_id,
        updatedTotals: null,
      });
    } else {
      setMeter(null);
    }
    if (res.next) {
      setReply(res.next);
      setText("");
      setClassification(null);
      setMicMessage(null);
      setError(null);
      if (demoVoice && !muted) {
        speakNow(res.reply_text);
        speakNow(res.next.roast_text);
      }
      if (res.audio || res.next.audio) {
        void playSequence([res.audio, res.next.audio]);
      }
    } else {
      setPhase("ended");
      setEndedReason(res.hung_up ? "hung_up" : action === "end" ? "user_ended" : "completed");
      setHungUp(res.hung_up);
      setClosingLine(res.reply_text);
      stopSpeech();
      stopAudio();
    }
  }

  async function submitTurn(action: "respond" | "skip" | "end") {
    if (busy) return;
    if (action === "respond") {
      if (!text.trim()) {
        setError(t(lang, "call_err_text"));
        return;
      }
      if (!classification) {
        setError(t(lang, "call_err_class"));
        return;
      }
    }
    const requestId = pendingRequestId.current ?? newRequestId();
    pendingRequestId.current = requestId;
    setBusy(true);
    setError(null);
    try {
      const res = await api.turn(session.token, {
        session_id: session.sessionId,
        turn_id: reply.turn_id,
        request_id: requestId,
        text_excuse: action === "respond" ? text.trim() : null,
        classification: action === "respond" ? classification : null,
        action,
      });
      pendingRequestId.current = null;
      handleTurnResponse(res, action);
    } catch (err) {
      if (err instanceof ApiError && err.code === "CALL_ENDED") {
        pendingRequestId.current = null;
        setPhase("ended");
        setEndedReason("completed");
        setClosingLine(t(lang, "call_ended_note"));
        return;
      }
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  async function changeClassification(next: Classification) {
    if (!meter || overrideBusy) return;
    setOverrideBusy(true);
    setOverrideError(null);
    try {
      const res = await api.overrideClassification(session.sessionId, session.token, meter.txnId, next);
      setTxns((prev) => prev.map((tx) => (tx.id === res.transaction.id ? res.transaction : tx)));
      setMeter((m) =>
        m
          ? {
              ...m,
              userClassification: next,
              updatedTotals: {
                d: res.confirmed_discretionary_paise,
                i: res.confirmed_impulse_paise,
              },
            }
          : m,
      );
      setOverrideOpen(false);
    } catch (err) {
      setOverrideError(errorMessage(err));
    } finally {
      setOverrideBusy(false);
    }
  }

  function answer() {
    setPhase("active");
    setElapsed(0);
    if (demoVoice && !muted) speakNow(reply.roast_text);
    if (reply.audio) void playAudio(reply.audio);
  }

  async function decline() {
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      const res = await api.turn(session.token, {
        session_id: session.sessionId,
        turn_id: reply.turn_id,
        request_id: newRequestId(),
        text_excuse: null,
        classification: null,
        action: "end",
      });
      setClosingLine(res.reply_text);
      setEndedReason("declined");
      setPhase("ended");
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  function toggleMute() {
    if (!muted) {
      stopSpeech();
      stopAudio();
      setMuted(true);
    } else {
      setMuted(false);
    }
  }

  function toggleDemoVoice() {
    if (!demoVoice) {
      setDemoVoice(true);
      if (phase === "active" && !muted) speakNow(reply.roast_text);
    } else {
      setDemoVoice(false);
      stopSpeech();
    }
  }

  async function startRecording() {
    if (recording || transcribing || busy) return;
    if (!micConsent) {
      setMicMessage(t(lang, "call_mic_consent_required"));
      return;
    }
    recordingRequestedRef.current = true;
    setMicMessage(null);
    if (
      typeof navigator === "undefined" ||
      !navigator.mediaDevices?.getUserMedia ||
      typeof MediaRecorder === "undefined"
    ) {
      recordingRequestedRef.current = false;
      setMicMessage(t(lang, "call_mic_unsupported"));
      textareaRef.current?.focus();
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (!recordingRequestedRef.current) {
        stream.getTracks().forEach((tr) => tr.stop());
        return;
      }
      const preferred =
        ["audio/webm", "audio/mp4", "audio/ogg"].find((m) => MediaRecorder.isTypeSupported(m)) ?? "";
      const rec = preferred
        ? new MediaRecorder(stream, { mimeType: preferred })
        : new MediaRecorder(stream);
      chunksRef.current = [];
      rec.ondataavailable = (e) => {
        if (e.data.size > 0) chunksRef.current.push(e.data);
      };
      rec.onstop = () => {
        stream.getTracks().forEach((tr) => tr.stop());
        const blob = new Blob(chunksRef.current, {
          type: rec.mimeType || preferred || "audio/webm",
        });
        void uploadRecording(blob);
      };
      mediaRecorderRef.current = rec;
      rec.start();
      setRecording(true);
      setRecordSeconds(0);
      recordStartRef.current = Date.now();
      recordTimerRef.current = window.setInterval(() => {
        const s = Math.floor((Date.now() - recordStartRef.current) / 1000);
        setRecordSeconds(s);
        if (s >= 30) stopRecording();
      }, 250);
    } catch {
      recordingRequestedRef.current = false;
      setMicMessage(t(lang, "call_mic_denied"));
      textareaRef.current?.focus();
    }
  }

  function stopRecording() {
    recordingRequestedRef.current = false;
    const rec = mediaRecorderRef.current;
    if (rec && rec.state !== "inactive") rec.stop();
    mediaRecorderRef.current = null;
    if (recordTimerRef.current !== null) {
      window.clearInterval(recordTimerRef.current);
      recordTimerRef.current = null;
    }
    setRecording(false);
  }

  async function uploadRecording(blob: Blob) {
    if (blob.size === 0) return;
    if (blob.size > 3 * 1024 * 1024) {
      setMicMessage(t(lang, "call_mic_too_big"));
      return;
    }
    setTranscribing(true);
    try {
      const res = await api.transcribe(session.token, session.sessionId, blob);
      setText(res.transcript);
      setMicMessage(t(lang, "call_mic_ready"));
      textareaRef.current?.focus();
    } catch (err) {
      const e = err instanceof ApiError ? err : null;
      setMicMessage(
        e?.code === "PROVIDER_UNAVAILABLE"
          ? t(lang, "call_mic_unavailable")
          : t(lang, "call_mic_failed"),
      );
      textareaRef.current?.focus();
    } finally {
      setTranscribing(false);
    }
  }

  // -------------------------------------------------------------------------
  // Incoming call
  // -------------------------------------------------------------------------
  if (phase === "incoming") {
    return (
      <div className="mx-auto flex min-h-[calc(100vh-84px)] w-full max-w-md flex-col items-center justify-between px-5 pb-10 pt-6 text-center">
        <div className="flex flex-col items-center">
          <span className="badge border-amber/30 text-amber">{t(lang, "call_fictional_badge")}</span>
          <div className="relative mt-14 grid h-44 w-44 place-items-center">
            <span className="animate-ring absolute inset-0 rounded-full border border-signal/50" />
            <span
              className="animate-ring absolute inset-0 rounded-full border border-signal/40"
              style={{ animationDelay: "0.8s" }}
            />
            <span
              className="animate-ring absolute inset-0 rounded-full border border-signal/30"
              style={{ animationDelay: "1.6s" }}
            />
            <span className="animate-shake relative grid h-24 w-24 place-items-center rounded-full bg-signal text-ink-950 shadow-[0_0_60px_rgba(255,90,54,0.45)]">
              <PhoneIcon className="h-10 w-10" />
            </span>
          </div>
          <p className="mt-10 text-xs font-semibold uppercase tracking-[0.28em] text-mist">
            {t(lang, "call_incoming")}
          </p>
          <h1 className="mt-2 text-4xl font-bold tracking-tight">{t(lang, "call_future_you")}</h1>
          <p className="mt-2 text-sm text-mist">
            {session.targets.length === 1
              ? t(lang, "call_wants_one")
              : t(lang, "call_wants", { n: session.targets.length })}
          </p>
          <p className="mt-1 text-xs text-fog">{t(lang, "call_incoming_sub")}</p>
        </div>

        {error ? (
          <div className="w-full">
            <Banner tone="error">{error}</Banner>
          </div>
        ) : null}

        <div className="flex w-full items-center justify-center gap-12">
          <div className="flex flex-col items-center gap-2">
            <button
              type="button"
              onClick={() => void decline()}
              disabled={busy}
              className="grid h-16 w-16 place-items-center rounded-full bg-ink-700 text-signal-soft transition hover:bg-ink-600 disabled:opacity-50"
              aria-label={t(lang, "call_decline")}
            >
              {busy ? <Spinner /> : <PhoneOffIcon className="h-7 w-7" />}
            </button>
            <span className="text-xs text-mist">{t(lang, "call_decline")}</span>
          </div>
          <div className="flex flex-col items-center gap-2">
            <button
              type="button"
              onClick={answer}
              className="grid h-16 w-16 place-items-center rounded-full bg-mint text-ink-950 shadow-[0_0_40px_rgba(61,220,151,0.35)] transition hover:brightness-110"
              aria-label={t(lang, "call_answer")}
            >
              <PhoneIcon className="h-7 w-7" />
            </button>
            <span className="text-xs text-mist">{t(lang, "call_answer")}</span>
          </div>
        </div>
      </div>
    );
  }

  // -------------------------------------------------------------------------
  // Call ended
  // -------------------------------------------------------------------------
  if (phase === "ended") {
    const title = hungUp
      ? t(lang, "call_hung_up")
      : endedReason === "declined"
        ? t(lang, "call_declined")
        : endedReason === "user_ended"
          ? t(lang, "call_you_ended")
          : t(lang, "call_wrap");
    return (
      <div className="mx-auto flex min-h-[calc(100vh-84px)] w-full max-w-lg flex-col items-center justify-center px-5 pb-16 text-center">
        <span
          className={`grid h-16 w-16 place-items-center rounded-full border ${
            hungUp
              ? "border-signal/50 bg-signal/15 text-signal"
              : "border-white/10 bg-white/[0.04] text-mist"
          }`}
        >
          <PhoneOffIcon className="h-7 w-7" />
        </span>
        <p className="mt-6 text-xs font-semibold uppercase tracking-[0.24em] text-fog">
          {t(lang, "call_ended")}
        </p>
        <h1 className="mt-2 text-3xl font-bold tracking-tight">{title}</h1>
        <p className="mt-4 max-w-md text-base leading-relaxed text-mist">{closingLine}</p>
        <div className="mt-8">
          <button
            type="button"
            className="btn btn-primary px-6 py-3 text-sm"
            onClick={() => onCallEnded(endedReason ?? "completed")}
          >
            <ReceiptIcon className="h-4 w-4" />
            {t(lang, "call_open_autopsy")}
          </button>
        </div>
        <p className="mt-4 text-xs text-fog">{t(lang, "call_ended_note")}</p>
      </div>
    );
  }

  // -------------------------------------------------------------------------
  // Active call
  // -------------------------------------------------------------------------
  return (
    <div className="mx-auto w-full max-w-2xl px-5 pb-16 pt-2 sm:px-8">
      <div className="flex items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <span className="grid h-10 w-10 place-items-center rounded-full bg-signal/15 text-signal">
            <PhoneIcon className="h-5 w-5" />
          </span>
          <div>
            <p className="text-sm font-semibold leading-tight">{t(lang, "call_future_you")}</p>
            <p className="text-[11px] text-fog">
              {t(lang, "call_active_sub", { time: formatDuration(elapsed), lang: session.language })}
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <span className="badge border-white/10 text-mist">
            {t(lang, "call_round", { n: reply.round, m: session.targets.length })}
          </span>
          <button
            type="button"
            onClick={toggleMute}
            className="grid h-9 w-9 place-items-center rounded-full border border-white/10 bg-white/[0.03] text-mist transition hover:text-paper"
            aria-label={muted ? "Unmute audio" : "Mute audio"}
            aria-pressed={muted}
          >
            {muted ? <VolumeXIcon className="h-4 w-4" /> : <VolumeIcon className="h-4 w-4" />}
          </button>
        </div>
      </div>

      <div className="mt-4 flex items-center gap-1.5" aria-hidden="true">
        {session.targets.map((id, i) => (
          <span
            key={id}
            className={`h-1.5 flex-1 rounded-full ${
              i + 1 < reply.round
                ? "bg-mint/70"
                : i + 1 === reply.round
                  ? "bg-signal"
                  : "bg-white/10"
            }`}
          />
        ))}
      </div>
      {session.hangupEnabled ? (
        <p className="mt-2 text-[11px] font-semibold text-signal-soft">
          {t(lang, "meter_strikes", { n: Math.min(strikes, 2) })}
        </p>
      ) : null}

      {activeTxn ? (
        <div className="mt-5 rounded-2xl border border-amber/40 bg-amber/[0.06] p-4 sm:p-5">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0">
              <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-amber">
                {t(lang, "call_verified")}
              </p>
              <p className="mt-1 truncate text-lg font-bold tracking-tight">{activeTxn.merchant}</p>
              <p className="text-xs text-mist">
                {formatDateShort(activeTxn.date_local)}
                {formatTimeLocal(activeTxn.timestamp)
                  ? ` · ${formatTimeLocal(activeTxn.timestamp)} local`
                  : ` · ${t(lang, "call_time_missing")}`}
              </p>
            </div>
            <div className="shrink-0 text-right">
              <p className="font-mono text-2xl font-bold tracking-tight">
                {formatPaise(activeTxn.amount_paise)}
              </p>
              <span className="badge mt-1 border-white/10 text-mist">
                {CLASSIFICATION_LABELS[session.language][activeTxn.classification]}
              </span>
            </div>
          </div>
        </div>
      ) : null}

      <div className="mt-5" aria-live="polite">
        {feedback ? (
          <div className="animate-fade-up mb-3 rounded-2xl border border-white/10 bg-white/[0.03] px-4 py-3">
            <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-fog">
              {t(lang, "call_reacts")}
            </p>
            <p className="mt-1 text-sm leading-relaxed text-mist">{feedback}</p>
          </div>
        ) : null}

        {meter ? (
          <div className="animate-fade-up mb-4 rounded-2xl border border-amber/30 bg-amber/[0.05] p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-amber">
                {t(lang, "meter_title")}
              </p>
              <span className="badge border-white/10 text-mist">
                {meter.assessment.source === "prism"
                  ? t(lang, "meter_source_prism")
                  : meter.assessment.source === "rubric"
                    ? t(lang, "meter_source_rubric")
                    : t(lang, "meter_source_unknown")}
                {meter.assessment.confidence !== null
                  ? ` · ${t(lang, "meter_confidence", {
                      pct: Math.round(meter.assessment.confidence * 100),
                    })}`
                  : ""}
              </span>
            </div>
            <div
              className="mt-3 grid grid-cols-5 gap-1.5"
              role="img"
              aria-label={`Excuse-O-Meter: ${CLASSIFICATION_LABELS[session.language][meter.assessment.label]}`}
            >
              {CLASSIFICATIONS.map((c) => (
                <div
                  key={c}
                  className={`rounded-lg border px-1 py-2 text-center text-[10px] font-semibold ${
                    meter.assessment.label === c
                      ? "border-amber bg-amber text-ink-950"
                      : "border-white/10 bg-white/[0.02] text-fog"
                  }`}
                >
                  {CLASSIFICATION_LABELS[session.language][c]}
                </div>
              ))}
            </div>
            <p className="mt-2 text-sm leading-relaxed text-mist">{meter.assessment.reason}</p>
            <p className="mt-2 text-xs font-semibold text-paper">
              {t(lang, "meter_your_class", {
                label: CLASSIFICATION_LABELS[session.language][meter.userClassification ?? "uncertain"],
              })}
            </p>
            {meter.updatedTotals ? (
              <p className="mt-1 text-xs text-mint">
                {t(lang, "meter_updated", {
                  d: formatPaise(meter.updatedTotals.d),
                  i: formatPaise(meter.updatedTotals.i),
                })}
              </p>
            ) : null}
            {!overrideOpen ? (
              <button
                type="button"
                className="btn btn-ghost mt-2 px-2 py-1 text-xs text-amber"
                onClick={() => setOverrideOpen(true)}
                disabled={busy}
              >
                {t(lang, "meter_disagree")}
              </button>
            ) : (
              <div className="mt-2">
                <div className="flex flex-wrap gap-1.5">
                  {CLASSIFICATIONS.map((c) => (
                    <button
                      key={c}
                      type="button"
                      onClick={() => void changeClassification(c)}
                      disabled={overrideBusy}
                      aria-pressed={meter.userClassification === c}
                      className={`rounded-full border px-2.5 py-1 text-[11px] font-semibold transition ${
                        meter.userClassification === c
                          ? "border-mint bg-mint text-ink-950"
                          : "border-white/12 bg-white/[0.03] text-paper hover:border-white/30"
                      }`}
                    >
                      {CLASSIFICATION_LABELS[session.language][c]}
                    </button>
                  ))}
                </div>
                {overrideError ? (
                  <p className="mt-1 text-xs text-signal-soft" role="alert">
                    {overrideError}
                  </p>
                ) : null}
              </div>
            )}
          </div>
        ) : null}

        <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-signal-soft">
          {t(lang, "call_asks")}
        </p>
        <p className="mt-2 text-2xl font-semibold leading-snug tracking-tight sm:text-[1.75rem]">
          {reply.roast_text}
        </p>
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-2">
        {reply.audio ? (
          <button
            type="button"
            className="btn btn-secondary px-3 py-1.5 text-xs"
            onClick={() => void playAudio(reply.audio as AudioPayload)}
            disabled={muted}
          >
            <PlayIcon className="h-3.5 w-3.5" />
            {t(lang, "call_replay")}
          </button>
        ) : (
          <span className="badge border-white/10 text-fog">{t(lang, "call_captions_only")}</span>
        )}
        <label className="inline-flex cursor-pointer items-center gap-2 rounded-full border border-white/10 bg-white/[0.03] px-3 py-1.5 text-xs text-mist">
          <input
            type="checkbox"
            className="h-3.5 w-3.5 accent-mint"
            checked={demoVoice}
            onChange={toggleDemoVoice}
          />
          {t(lang, "call_demo_voice")}
        </label>
      </div>
      <p className="mt-1 text-[11px] text-fog">{t(lang, "call_demo_voice_note")}</p>

      <div className="mt-6 rounded-3xl border border-white/10 bg-ink-900/80 p-4 sm:p-5">
        <label
          htmlFor="excuse"
          className="text-xs font-semibold uppercase tracking-[0.16em] text-mist"
        >
          {t(lang, "call_answer_label")}
        </label>
        <textarea
          id="excuse"
          ref={textareaRef}
          className="field mt-2 min-h-[92px] resize-y"
          maxLength={1000}
          value={text}
          onChange={(e) => setText(e.target.value)}
          placeholder={t(lang, "call_answer_placeholder")}
          disabled={busy}
        />
        <div className="mt-1 flex justify-between text-[11px] text-fog">
          <span>{t(lang, "call_no_mic")}</span>
          <span>{text.length}/1000</span>
        </div>

        <p className="mt-4 text-xs font-semibold uppercase tracking-[0.16em] text-mist">
          {t(lang, "call_classify")}
        </p>
        <div className="mt-2 flex flex-wrap gap-2">
          {CLASSIFICATIONS.map((c) => (
            <button
              key={c}
              type="button"
              onClick={() => setClassification(c)}
              aria-pressed={classification === c}
              title={CLASSIFICATION_HINTS[c]}
              className={`rounded-full border px-3 py-1.5 text-xs font-semibold transition ${
                classification === c
                  ? "border-amber bg-amber text-ink-950"
                  : "border-white/12 bg-white/[0.03] text-paper hover:border-white/30"
              }`}
            >
              {CLASSIFICATION_LABELS[session.language][c]}
            </button>
          ))}
        </div>
        <p className="mt-2 text-[11px] text-fog">
          {classification ? CLASSIFICATION_HINTS[classification] : t(lang, "call_classify_hint")}
        </p>
        {classification === "impulse" ? (
          <p className="mt-1 text-[11px] text-amber">{t(lang, "call_impulse_confirm")}</p>
        ) : null}

        {error ? (
          <div className="mt-3">
            <Banner tone="error">{error}</Banner>
          </div>
        ) : null}
        {micMessage ? (
          <div className="mt-3">
            <Banner tone="info">{micMessage}</Banner>
          </div>
        ) : null}

        <div className="mt-4 flex flex-wrap items-center gap-2">
          <button
            type="button"
            className="btn btn-primary min-w-[9rem] flex-1 px-5 py-3 text-sm"
            onClick={() => void submitTurn("respond")}
            disabled={busy || !text.trim() || !classification}
          >
            {busy ? <Spinner /> : <ArrowRightIcon className="h-4 w-4" />}
            {t(lang, "call_send")}
          </button>
          <button
            type="button"
            className="btn btn-secondary px-4 py-3 text-sm"
            onClick={() => void submitTurn("skip")}
            disabled={busy}
          >
            <SkipIcon className="h-4 w-4" />
            {t(lang, "call_skip")}
          </button>
          <button
            type="button"
            className="btn btn-ghost px-4 py-3 text-sm"
            onClick={() => void submitTurn("end")}
            disabled={busy}
          >
            <PhoneOffIcon className="h-4 w-4" />
            {t(lang, "call_end")}
          </button>
        </div>

        <label className="mt-4 flex cursor-pointer items-start gap-2 text-xs text-mist">
          <input
            type="checkbox"
            className="mt-0.5 h-3.5 w-3.5 accent-mint"
            checked={micConsent}
            onChange={(e) => setMicConsent(e.target.checked)}
            disabled={recording || transcribing}
          />
          <span>{t(lang, "call_mic_consent")}</span>
        </label>

        <div className="mt-3 flex items-center gap-3 rounded-2xl border border-white/10 bg-white/[0.02] p-3">
          <button
            type="button"
            disabled={busy || transcribing}
            aria-label={t(lang, "call_hold")}
            aria-pressed={recording}
            onContextMenu={(e) => e.preventDefault()}
            onPointerDown={(e) => {
              e.preventDefault();
              try {
                e.currentTarget.setPointerCapture(e.pointerId);
              } catch {
                // Pointer capture is best-effort.
              }
              void startRecording();
            }}
            onPointerUp={(e) => {
              e.preventDefault();
              stopRecording();
            }}
            onPointerCancel={() => stopRecording()}
            onKeyDown={(e) => {
              if ((e.key === " " || e.key === "Enter") && !e.repeat) {
                e.preventDefault();
                void startRecording();
              }
            }}
            onKeyUp={(e) => {
              if (e.key === " " || e.key === "Enter") {
                e.preventDefault();
                stopRecording();
              }
            }}
            className={`grid h-14 w-14 shrink-0 touch-none select-none place-items-center rounded-full border-2 transition disabled:opacity-50 ${
              recording
                ? "animate-pulse border-signal bg-signal text-ink-950"
                : "border-white/15 bg-white/[0.04] text-paper hover:border-signal/60"
            }`}
          >
            {transcribing ? <Spinner className="h-5 w-5" /> : <MicIcon className="h-6 w-6" />}
          </button>
          <div className="min-w-0 text-xs text-mist">
            <p className="font-semibold text-paper">
              {recording
                ? t(lang, "call_recording", { t: formatDuration(recordSeconds) })
                : transcribing
                  ? t(lang, "call_transcribing")
                  : t(lang, "call_hold")}
            </p>
            <p className="mt-0.5 text-fog">
              {recording ? t(lang, "call_release") : t(lang, "call_voice_optional")}
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}
