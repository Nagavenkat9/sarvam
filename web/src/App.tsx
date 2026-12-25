import { useEffect, useState } from "react";
import { API_BASE, USE_MOCK, api, errorMessage } from "./api/client";
import type { CallReply, HealthResponse, Language, ProviderStatus } from "./api/types";
import { Banner } from "./components/Banner";
import { Header } from "./components/Header";
import { AutopsyScreen } from "./screens/AutopsyScreen";
import { CallScreen } from "./screens/CallScreen";
import { SetupScreen } from "./screens/SetupScreen";
import { t } from "./lib/ui";
import type { ActiveCallSession, SessionBase } from "./types";

type Stage = "setup" | "call" | "autopsy";

const RELEASE_LANGUAGES: Language[] = ["hinglish", "hindi", "telugu", "english"];
const LOCAL_PROVIDERS: ProviderStatus = {
  vision: false,
  stt: false,
  tts: false,
  prism: false,
  mayura: false,
  clone: false,
};

export default function App() {
  const [stage, setStage] = useState<Stage>("setup");
  const [session, setSession] = useState<SessionBase | null>(null);
  const [callReply, setCallReply] = useState<CallReply | null>(null);
  const [endedReason, setEndedReason] = useState<string | null>(null);
  const [health, setHealth] = useState<HealthResponse | null>(null);
  const [apiOffline, setApiOffline] = useState(false);
  const [healthError, setHealthError] = useState<string | null>(null);
  const [uiLang, setUiLang] = useState<Language>("english");
  const [resetNotice, setResetNotice] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    api
      .getHealth()
      .then((h) => {
        if (!cancelled) {
          setHealth(h);
          setApiOffline(false);
        }
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setApiOffline(true);
          setHealthError(errorMessage(err));
        }
      });
    return () => {
      cancelled = true;
    };
  }, []);

  const availableLanguages: Language[] =
    health?.languages && health.languages.length > 0 ? health.languages : RELEASE_LANGUAGES;
  const providers: ProviderStatus = health?.providers ?? LOCAL_PROVIDERS;
  const mode = health?.mode ?? null;

  function scrollTop() {
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  function handleCallStarted(base: SessionBase, reply: CallReply) {
    setSession(base);
    setCallReply(reply);
    setEndedReason(null);
    setResetNotice(null);
    setStage("call");
    scrollTop();
  }

  function handleNeutralSummary(base: SessionBase) {
    setSession(base);
    setCallReply(null);
    setEndedReason("no_targets");
    setResetNotice(null);
    setStage("autopsy");
    scrollTop();
  }

  function handleCallEnded(reason: string) {
    setEndedReason(reason);
    setStage("autopsy");
    scrollTop();
  }

  function handleReset(cleanup?: string) {
    setSession(null);
    setCallReply(null);
    setEndedReason(null);
    setStage("setup");
    if (cleanup === "pending") setResetNotice(t(uiLang, "reset_cleanup_pending"));
    else if (cleanup === "failed") setResetNotice(t(uiLang, "reset_cleanup_failed"));
    else if (cleanup === "deleted") setResetNotice(t(uiLang, "reset_cleanup_deleted"));
    else setResetNotice(null);
    scrollTop();
  }

  const activeCall: ActiveCallSession | null =
    session && callReply ? { ...session, initialReply: callReply } : null;

  return (
    <div className="bg-stage min-h-screen">
      <Header
        mode={mode}
        apiOffline={apiOffline}
        lang={uiLang}
        languages={availableLanguages}
        onLangChange={setUiLang}
      />
      {apiOffline ? (
        <div className="mx-auto mb-4 w-full max-w-6xl px-5 sm:px-8">
          <Banner tone="error">
            Can&apos;t reach the API at <span className="font-mono">{API_BASE}</span>.{" "}
            {USE_MOCK
              ? "Mock mode is enabled but failed to start."
              : "Start the Rust server with cargo run in server/ (default http://127.0.0.1:8080) and reload."}{" "}
            {healthError}
          </Banner>
        </div>
      ) : null}

      <main>
        {stage === "setup" ? (
          <SetupScreen
            lang={uiLang}
            onLangChange={setUiLang}
            availableLanguages={availableLanguages}
            providers={providers}
            resetNotice={resetNotice}
            onDismissResetNotice={() => setResetNotice(null)}
            onCallStarted={handleCallStarted}
            onNeutralSummary={handleNeutralSummary}
          />
        ) : null}
        {stage === "call" && activeCall ? (
          <CallScreen session={activeCall} lang={uiLang} onCallEnded={handleCallEnded} />
        ) : null}
        {stage === "autopsy" && session ? (
          <AutopsyScreen
            session={session}
            lang={uiLang}
            endedReason={endedReason}
            providerMode={mode}
            onReset={handleReset}
          />
        ) : null}
      </main>

      <footer className="mx-auto w-full max-w-6xl px-5 pb-10 text-center text-[11px] leading-relaxed text-fog sm:px-8">
        <p>{t(uiLang, "footer_line1")}</p>
        <p className="mt-1">{t(uiLang, "footer_line2")}</p>
      </footer>
    </div>
  );
}
