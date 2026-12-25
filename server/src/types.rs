// Domain types for the Call From Broke You (2027) API contract v0.2.
// Field names are identical to PRD.md Section 5.

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Language {
    Hinglish,
    Hindi,
    Telugu,
    English,
    Tamil,
}

impl Language {
    /// Release languages (always enabled).
    pub const RELEASE: [Language; 4] = [
        Language::Hinglish,
        Language::Hindi,
        Language::Telugu,
        Language::English,
    ];

    pub fn parse(value: &str) -> Option<Self> {
        match value {
            "hinglish" => Some(Self::Hinglish),
            "hindi" => Some(Self::Hindi),
            "telugu" => Some(Self::Telugu),
            "english" => Some(Self::English),
            "tamil" => Some(Self::Tamil),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Hinglish => "hinglish",
            Self::Hindi => "hindi",
            Self::Telugu => "telugu",
            Self::English => "english",
            Self::Tamil => "tamil",
        }
    }

    /// BCP-47 code used for speech synthesis and translation.
    pub fn bcp47(self) -> &'static str {
        match self {
            Self::Hinglish | Self::Hindi => "hi-IN",
            Self::Telugu => "te-IN",
            Self::English => "en-IN",
            Self::Tamil => "ta-IN",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Tone {
    Gentle,
    Playful,
}

impl Tone {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Gentle => "gentle",
            Self::Playful => "playful",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Persona {
    FutureYou,
    CaUncle,
    DisappointedDad,
}

impl Persona {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::FutureYou => "future_you",
            Self::CaUncle => "ca_uncle",
            Self::DisappointedDad => "disappointed_dad",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Direction {
    Debit,
    Credit,
    Refund,
    Transfer,
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Classification {
    Essential,
    Planned,
    Discretionary,
    Impulse,
    Uncertain,
}

impl Classification {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Essential => "essential",
            Self::Planned => "planned",
            Self::Discretionary => "discretionary",
            Self::Impulse => "impulse",
            Self::Uncertain => "uncertain",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Origin {
    Extracted,
    Sample,
    UserCorrected,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AssumptionSource {
    UserBudget,
    StatementRepresentative,
}

impl AssumptionSource {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::UserBudget => "user_budget",
            Self::StatementRepresentative => "statement_representative",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SessionStatus {
    Review,
    Ready,
    InCall,
    Complete,
    Ended,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EndedReason {
    Completed,
    UserEnded,
    Declined,
    NoTargets,
    HungUp,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TurnAction {
    Respond,
    Skip,
    End,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AssessmentSource {
    Prism,
    Llm,
    User,
    Rubric,
    Unknown,
}

impl AssessmentSource {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Prism => "prism",
            Self::Llm => "llm",
            Self::User => "user",
            Self::Rubric => "rubric",
            Self::Unknown => "unknown",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct TransactionSource {
    pub page: Option<u32>,
    pub row_ref: Option<String>,
    pub origin: Origin,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct TransactionItem {
    pub id: String,
    pub timestamp: Option<String>,
    pub date_local: Option<String>,
    pub merchant: String,
    pub amount_paise: i64,
    pub currency: String,
    pub direction: Direction,
    pub classification: Classification,
    pub confirmed: bool,
    pub excluded: bool,
    pub source: TransactionSource,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct StatementPeriod {
    pub start: Option<String>,
    pub end: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct AudioPayload {
    pub base64: String,
    pub mime: String,
    pub duration_ms: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct CallReply {
    pub round: u8,
    pub turn_id: String,
    pub active_txn_id: String,
    pub roast_text: String,
    pub audio: Option<AudioPayload>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Assessment {
    pub label: Classification,
    pub reason: String,
    pub source: AssessmentSource,
    /// Illustrative confidence from Prism (0..1) when available; null for the
    /// local rubric. Never presented as a fact about the user.
    #[serde(default)]
    pub confidence: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct TurnResponse {
    pub user_transcript: String,
    pub assessment: Assessment,
    /// The user's own classification. This is what drives financial totals.
    #[serde(default)]
    pub user_classification: Option<Classification>,
    pub strikes_total: u32,
    pub call_ended: bool,
    pub hung_up: bool,
    pub next: Option<CallReply>,
    pub reply_text: String,
    pub audio: Option<AudioPayload>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SanitizedTransaction {
    pub id: String,
    pub date_local: Option<String>,
    pub merchant: String,
    pub amount_paise: i64,
    pub currency: String,
    pub classification: Classification,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct AutopsyResponse {
    pub statement_period: Option<StatementPeriod>,
    pub confirmed_discretionary_paise: i64,
    pub confirmed_impulse_paise: i64,
    pub worst_txn: Option<SanitizedTransaction>,
    pub reviewed_count: usize,
    pub habit_options: Vec<String>,
    pub export_audio: Option<AudioPayload>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SavingsResult {
    pub monthly_savings_paise: i64,
    pub annual_savings_paise: i64,
    pub monthly_cap_paise: i64,
    pub assumption_source: AssumptionSource,
    pub habit: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SampleSummary {
    pub id: String,
    pub label: String,
    pub description: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SampleDataset {
    pub id: String,
    pub label: String,
    pub description: String,
    pub statement_period: StatementPeriod,
    pub transactions: Vec<TransactionItem>,
}
