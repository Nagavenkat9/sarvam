// Structural validation helpers and request payloads. Serde validates
// structure, not truth: review and grounding rules live in handlers.rs.

use serde::Deserialize;

use crate::types::{Classification, Direction, Persona, StatementPeriod, Tone, TurnAction};

/// Validate a YYYY-MM-DD calendar date.
pub fn is_valid_date_string(value: &str) -> bool {
    if !value.is_ascii() {
        return false;
    }
    let b = value.as_bytes();
    if b.len() != 10 || b[4] != b'-' || b[7] != b'-' {
        return false;
    }
    let (Ok(y), Ok(m), Ok(d)) = (
        value[0..4].parse::<i32>(),
        value[5..7].parse::<u32>(),
        value[8..10].parse::<u32>(),
    ) else {
        return false;
    };
    if !(1..=12).contains(&m) || d < 1 {
        return false;
    }
    let leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    let max_day = match m {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 => {
            if leap {
                29
            } else {
                28
            }
        }
        _ => return false,
    };
    d <= max_day
}

/// Validate an ISO 8601 timestamp with an explicit offset or Z.
/// Example: 2026-12-18T02:14:00+05:30
pub fn is_valid_timestamp(value: &str) -> bool {
    if !value.is_ascii() {
        return false;
    }
    let b = value.as_bytes();
    if b.len() < 20 {
        return false;
    }
    if b[10] != b'T' || b[13] != b':' || b[16] != b':' {
        return false;
    }
    if !is_valid_date_string(&value[0..10]) {
        return false;
    }
    let (Ok(h), Ok(mi), Ok(se)) = (
        value[11..13].parse::<u32>(),
        value[14..16].parse::<u32>(),
        value[17..19].parse::<u32>(),
    ) else {
        return false;
    };
    if h > 23 || mi > 59 || se > 59 {
        return false;
    }
    let mut rest = &value[19..];
    if let Some(after_dot) = rest.strip_prefix('.') {
        let digits = after_dot.bytes().take_while(|c| c.is_ascii_digit()).count();
        if !(1..=3).contains(&digits) {
            return false;
        }
        rest = &after_dot[digits..];
    }
    if rest == "Z" {
        return true;
    }
    let rb = rest.as_bytes();
    if rb.len() != 6 || (rb[0] != b'+' && rb[0] != b'-') || rb[3] != b':' {
        return false;
    }
    let (Ok(th), Ok(tm)) = (rest[1..3].parse::<u32>(), rest[4..6].parse::<u32>()) else {
        return false;
    };
    th <= 14 && tm <= 59 && !(th == 14 && tm > 0)
}

/// Local date carried by an offset-aware timestamp string.
pub fn local_date_of_timestamp(timestamp: &str) -> &str {
    &timestamp[0..10]
}

pub fn is_valid_id(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= 64
        && value
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || c == b'_')
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ParseSampleRequest {
    pub sample_id: String,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ReviewTransaction {
    pub id: String,
    pub amount_paise: i64,
    pub merchant: String,
    pub timestamp: Option<String>,
    pub date_local: Option<String>,
    pub direction: Direction,
    pub classification: Classification,
    pub excluded: bool,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ReviewRequest {
    pub transactions: Vec<ReviewTransaction>,
    pub target_txn_ids: Vec<String>,
    pub statement_period: Option<StatementPeriod>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VoicePresetRequest {
    pub persona: Persona,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CallStartRequest {
    pub session_id: String,
    pub language: String,
    pub tone: Tone,
    pub request_id: String,
    /// Optional dramatic hang-up after two self-confirmed impulses. Default off.
    #[serde(default)]
    pub hangup_enabled: Option<bool>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct OverrideClassificationRequest {
    pub classification: Classification,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TranslateRequest {
    pub text: String,
    pub target_language: String,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CallTurnRequest {
    pub session_id: String,
    pub turn_id: String,
    pub request_id: String,
    pub text_excuse: Option<String>,
    pub classification: Option<Classification>,
    pub action: TurnAction,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SavingsRequest {
    pub monthly_discretionary_paise: i64,
    pub reduction_bps: i64,
    pub assumption_source: crate::types::AssumptionSource,
    pub habit: String,
}
