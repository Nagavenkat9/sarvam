// F02 — Document extraction mapping.
//
// The extraction schema below is sent to Sarvam Document AI Extract
// (POST /doc-ai/v1/job/extract). The provider returns candidate rows; they are
// NOT verified truth. Every row is mapped to an unconfirmed TransactionItem
// with classification "uncertain" and origin "extracted" so the user must
// review and confirm it before any call or total.

use serde_json::{json, Value};

use crate::money::MAX_AMOUNT_PAISE;
use crate::schemas::{is_valid_date_string, is_valid_timestamp};
use crate::types::{
    Classification, Direction, Origin, StatementPeriod, TransactionItem, TransactionSource,
};

pub const MAX_EXTRACTED_TRANSACTIONS: usize = 200;

/// JSON schema for Sarvam Document AI Extract (bank / UPI / wallet statements).
pub fn extraction_schema() -> Value {
    json!({
        "type": "object",
        "properties": {
            "statement_period_start": {
                "type": "string",
                "description": "Statement period start date as YYYY-MM-DD, or null if not shown"
            },
            "statement_period_end": {
                "type": "string",
                "description": "Statement period end date as YYYY-MM-DD, or null if not shown"
            },
            "transactions": {
                "type": "array",
                "description": "Every transaction row in the statement, in order",
                "items": {
                    "type": "object",
                    "properties": {
                        "date": {
                            "type": "string",
                            "description": "Transaction date as YYYY-MM-DD; null if illegible"
                        },
                        "time": {
                            "type": "string",
                            "description": "Transaction time as HH:MM:SS in 24-hour local time; null if not shown"
                        },
                        "merchant": {
                            "type": "string",
                            "description": "Merchant, payee or description as shown. Do not include account numbers or UPI IDs."
                        },
                        "amount": {
                            "type": "number",
                            "description": "Transaction amount in INR rupees as a positive number"
                        },
                        "direction": {
                            "type": "string",
                            "enum": ["debit", "credit", "refund", "transfer", "unknown"],
                            "description": "Money direction: debit (spent), credit (received), refund, transfer or unknown"
                        },
                        "confidence": {
                            "type": "number",
                            "description": "Optional 0 to 1 confidence for this row if available"
                        }
                    },
                    "required": ["date", "time", "merchant", "amount", "direction"]
                }
            }
        },
        "required": ["transactions"]
    })
}

#[derive(Debug, Clone)]
pub struct ExtractionOutcome {
    pub transactions: Vec<TransactionItem>,
    pub statement_period: Option<StatementPeriod>,
    pub skipped_rows: usize,
}

/// Map the provider's `result` object into unconfirmed transaction rows.
/// Returns Err with a user-safe message when nothing readable was extracted.
pub fn map_extraction_result(result: &Value) -> Result<ExtractionOutcome, String> {
    let rows = result
        .get("transactions")
        .and_then(|v| v.as_array())
        .ok_or_else(|| "No transactions table was found in this statement.".to_string())?;

    let mut transactions: Vec<TransactionItem> = Vec::new();
    let mut skipped_rows = 0usize;

    for (idx, row) in rows.iter().enumerate() {
        let Some(obj) = row.as_object() else {
            skipped_rows += 1;
            continue;
        };
        let amount_paise = match parse_amount_paise(obj.get("amount")) {
            Some(a) if a > 0 && a <= MAX_AMOUNT_PAISE => a,
            _ => {
                skipped_rows += 1;
                continue;
            }
        };
        let date_local = obj
            .get("date")
            .and_then(|v| v.as_str())
            .and_then(normalize_date);
        let time = obj
            .get("time")
            .and_then(|v| v.as_str())
            .and_then(normalize_time);
        let timestamp = match (&date_local, &time) {
            (Some(d), Some(t)) => {
                // Indian statements show local wall-clock time without an
                // offset; record it as IST (+05:30) and disclose this in review.
                let ts = format!("{d}T{t}+05:30");
                if is_valid_timestamp(&ts) {
                    Some(ts)
                } else {
                    None
                }
            }
            _ => None,
        };
        let merchant =
            sanitize_merchant(obj.get("merchant").and_then(|v| v.as_str()).unwrap_or(""));
        let direction =
            parse_direction(obj.get("direction").and_then(|v| v.as_str()).unwrap_or(""));

        transactions.push(TransactionItem {
            id: format!("txn_{:02}", transactions.len() + 1),
            timestamp,
            date_local,
            merchant,
            amount_paise,
            currency: "INR".to_string(),
            direction,
            classification: Classification::Uncertain,
            confirmed: false,
            excluded: false,
            source: TransactionSource {
                page: None,
                row_ref: Some(format!("extract_{}", idx + 1)),
                origin: Origin::Extracted,
            },
        });
        if transactions.len() > MAX_EXTRACTED_TRANSACTIONS {
            return Err("Statement has more than 200 transactions.".to_string());
        }
    }

    if transactions.is_empty() {
        return Err("No readable transactions were found in this statement.".to_string());
    }

    let statement_period = derive_period(result, &transactions);
    Ok(ExtractionOutcome {
        transactions,
        statement_period,
        skipped_rows,
    })
}

fn derive_period(result: &Value, transactions: &[TransactionItem]) -> Option<StatementPeriod> {
    let mut start = result
        .get("statement_period_start")
        .and_then(|v| v.as_str())
        .and_then(normalize_date);
    let mut end = result
        .get("statement_period_end")
        .and_then(|v| v.as_str())
        .and_then(normalize_date);
    let min = transactions
        .iter()
        .filter_map(|t| t.date_local.clone())
        .min();
    let max = transactions
        .iter()
        .filter_map(|t| t.date_local.clone())
        .max();
    if start.is_none() {
        start = min;
    }
    if end.is_none() {
        end = max;
    }
    if let (Some(s), Some(e)) = (&start, &end) {
        if s > e {
            start = None;
            end = None;
        }
    }
    if start.is_none() && end.is_none() {
        None
    } else {
        Some(StatementPeriod { start, end })
    }
}

fn parse_amount_paise(value: Option<&Value>) -> Option<i64> {
    let amount: f64 = match value? {
        Value::Number(n) => n.as_f64()?,
        Value::String(s) => {
            let cleaned: String = s
                .chars()
                .filter(|c| c.is_ascii_digit() || *c == '.')
                .collect();
            cleaned.parse::<f64>().ok()?
        }
        _ => return None,
    };
    if !amount.is_finite() || amount < 0.0 {
        return None;
    }
    let paise = (amount * 100.0).round();
    if paise > MAX_AMOUNT_PAISE as f64 {
        return None;
    }
    Some(paise as i64)
}

fn month_number(name: &str) -> Option<u32> {
    let key: String = name
        .chars()
        .filter(|c| c.is_ascii_alphabetic())
        .take(3)
        .collect::<String>()
        .to_ascii_lowercase();
    let months = [
        "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec",
    ];
    months
        .iter()
        .position(|m| *m == key)
        .map(|i| (i + 1) as u32)
}

fn build_date(y: i32, m: u32, d: u32) -> Option<String> {
    let candidate = format!("{y:04}-{m:02}-{d:02}");
    if is_valid_date_string(&candidate) {
        Some(candidate)
    } else {
        None
    }
}

/// Accepts YYYY-MM-DD, DD/MM/YYYY, DD-MM-YYYY, YYYY/MM/DD, "03 Oct 2026",
/// "3 Oct 26" and "Oct 03, 2026". Returns YYYY-MM-DD or None.
pub fn normalize_date(raw: &str) -> Option<String> {
    let s = raw.trim();
    if s.is_empty() {
        return None;
    }
    if is_valid_date_string(s) {
        return Some(s.to_string());
    }
    let parts: Vec<&str> = s
        .split(['/', '-', '.'])
        .map(|p| p.trim())
        .filter(|p| !p.is_empty())
        .collect();
    if parts.len() == 3 && parts.iter().all(|p| p.chars().all(|c| c.is_ascii_digit())) {
        let nums: Vec<u32> = parts.iter().filter_map(|p| p.parse::<u32>().ok()).collect();
        if nums.len() == 3 {
            let (a, b, c) = (nums[0], nums[1], nums[2]);
            if parts[0].len() == 4 {
                return build_date(a as i32, b, c);
            }
            let year = if c < 100 { 2000 + c } else { c };
            return build_date(year as i32, b, a);
        }
    }
    let tokens: Vec<&str> = s
        .split_whitespace()
        .map(|t| t.trim_matches(','))
        .filter(|t| !t.is_empty())
        .collect();
    if tokens.len() == 3 {
        // "03 Oct 2026" / "3 Oct 26"
        if let (Ok(d), Some(m), Ok(y)) = (
            tokens[0].parse::<u32>(),
            month_number(tokens[1]),
            tokens[2].parse::<i32>(),
        ) {
            let year = if y < 100 { 2000 + y } else { y };
            return build_date(year, m, d);
        }
        // "Oct 03, 2026"
        if let (Some(m), Ok(d), Ok(y)) = (
            month_number(tokens[0]),
            tokens[1].parse::<u32>(),
            tokens[2].parse::<i32>(),
        ) {
            let year = if y < 100 { 2000 + y } else { y };
            return build_date(year, m, d);
        }
    }
    None
}

/// Accepts HH:MM, HH:MM:SS and 12-hour forms with AM/PM. Returns HH:MM:SS.
pub fn normalize_time(raw: &str) -> Option<String> {
    let s = raw.trim().to_ascii_uppercase();
    if s.is_empty() {
        return None;
    }
    let (body, meridiem) = if let Some(b) = s.strip_suffix("AM") {
        (b.trim().to_string(), Some(false))
    } else if let Some(b) = s.strip_suffix("PM") {
        (b.trim().to_string(), Some(true))
    } else {
        (s.clone(), None)
    };
    let parts: Vec<&str> = body.split(':').collect();
    if parts.len() < 2 || parts.len() > 3 {
        return None;
    }
    let mut h: u32 = parts[0].trim().parse().ok()?;
    let m: u32 = parts[1].trim().parse().ok()?;
    let sec: u32 = if parts.len() == 3 {
        parts[2].trim().parse().ok()?
    } else {
        0
    };
    if let Some(pm) = meridiem {
        if h == 0 || h > 12 {
            return None;
        }
        if pm && h < 12 {
            h += 12;
        }
        if !pm && h == 12 {
            h = 0;
        }
    }
    if h > 23 || m > 59 || sec > 59 {
        return None;
    }
    Some(format!("{h:02}:{m:02}:{sec:02}"))
}

fn parse_direction(raw: &str) -> Direction {
    match raw.trim().to_ascii_lowercase().as_str() {
        "debit" | "dr" | "withdrawal" | "withdrawn" | "payment" | "purchase" | "spent" => {
            Direction::Debit
        }
        "credit" | "cr" | "deposit" | "received" => Direction::Credit,
        "refund" | "reversal" | "refunded" => Direction::Refund,
        "transfer" | "neft" | "imps" | "rtgs" => Direction::Transfer,
        _ => Direction::Unknown,
    }
}

/// Remove UPI IDs, long digit runs (account/reference numbers) and control
/// characters from a merchant description before it is shown or stored.
pub fn sanitize_merchant(raw: &str) -> String {
    let cleaned: String = raw
        .chars()
        .map(|c| if c.is_control() { ' ' } else { c })
        .collect();
    let mut out: Vec<String> = Vec::new();
    for token in cleaned.split_whitespace() {
        if token.contains('@') {
            out.push("[redacted]".to_string());
            continue;
        }
        // Sanitize each slash-separated narration segment independently so
        // "UPI/23910293/Blinkit" keeps the merchant but loses the reference.
        let segments: Vec<String> = token
            .split('/')
            .map(|segment| {
                let mut run = 0usize;
                let mut max_run = 0usize;
                for ch in segment.chars() {
                    if ch.is_ascii_digit() {
                        run += 1;
                        max_run = max_run.max(run);
                    } else {
                        run = 0;
                    }
                }
                if max_run >= 8 {
                    "••••".to_string()
                } else {
                    segment.to_string()
                }
            })
            .collect();
        out.push(segments.join("/"));
    }
    let joined = out.join(" ").trim().to_string();
    let trimmed = joined.trim_matches(|c: char| c == '/' || c == '-' || c == '|' || c == ',');
    if trimmed.is_empty()
        || trimmed
            .chars()
            .all(|c| c == '•' || c == '[' || c == ']' || c == ' ')
    {
        return "Unknown merchant".to_string();
    }
    trimmed
        .chars()
        .take(80)
        .collect::<String>()
        .trim()
        .to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn schema_asks_for_transactions() {
        let schema = extraction_schema();
        assert_eq!(schema["type"], "object");
        assert!(schema["properties"]["transactions"]["items"]["properties"]["amount"].is_object());
    }

    #[test]
    fn maps_rows_to_unconfirmed_transactions() {
        let result = json!({
            "statement_period_start": "2026-11-26",
            "statement_period_end": "2026-12-25",
            "transactions": [
                {"date": "2026-12-18", "time": "02:14:00", "merchant": "Blinkit Commerce", "amount": 842, "direction": "debit"},
                {"date": "18/12/2026", "time": "2:14 PM", "merchant": "Swiggy", "amount": "385.50", "direction": "debit"},
                {"date": "2026-12-09", "time": null, "merchant": "Amazon", "amount": 1299, "direction": "refund"},
                {"date": "bad-date", "time": "10:00", "merchant": "Mystery", "amount": 50, "direction": "unknown"},
                {"date": "2026-12-01", "time": "10:00", "merchant": "Broken", "amount": null, "direction": "debit"}
            ]
        });
        let out = map_extraction_result(&result).unwrap();
        assert_eq!(out.transactions.len(), 4);
        assert_eq!(out.skipped_rows, 1);
        let first = &out.transactions[0];
        assert_eq!(first.id, "txn_01");
        assert_eq!(first.merchant, "Blinkit Commerce");
        assert_eq!(first.amount_paise, 84200);
        assert_eq!(
            first.timestamp.as_deref(),
            Some("2026-12-18T02:14:00+05:30")
        );
        assert_eq!(first.date_local.as_deref(), Some("2026-12-18"));
        assert_eq!(first.direction, Direction::Debit);
        assert_eq!(first.classification, Classification::Uncertain);
        assert!(!first.confirmed);
        assert_eq!(first.source.origin, Origin::Extracted);
        let second = &out.transactions[1];
        assert_eq!(second.date_local.as_deref(), Some("2026-12-18"));
        assert_eq!(
            second.timestamp.as_deref(),
            Some("2026-12-18T14:14:00+05:30")
        );
        assert_eq!(second.amount_paise, 38550);
        let third = &out.transactions[2];
        assert_eq!(third.direction, Direction::Refund);
        assert!(third.timestamp.is_none());
        assert_eq!(third.date_local.as_deref(), Some("2026-12-09"));
        let fourth = &out.transactions[3];
        assert!(fourth.date_local.is_none());
        assert!(fourth.timestamp.is_none());
        assert_eq!(
            out.statement_period.unwrap().start.as_deref(),
            Some("2026-11-26")
        );
    }

    #[test]
    fn rejects_empty_or_missing_tables() {
        assert!(map_extraction_result(&json!({})).is_err());
        assert!(map_extraction_result(&json!({"transactions": []})).is_err());
        assert!(map_extraction_result(&json!({"transactions": [{"amount": 0}]})).is_err());
    }

    #[test]
    fn normalizes_dates_and_times() {
        assert_eq!(normalize_date("2026-12-18").as_deref(), Some("2026-12-18"));
        assert_eq!(normalize_date("18/12/2026").as_deref(), Some("2026-12-18"));
        assert_eq!(normalize_date("18-12-2026").as_deref(), Some("2026-12-18"));
        assert_eq!(normalize_date("2026/12/18").as_deref(), Some("2026-12-18"));
        assert_eq!(normalize_date("03 Oct 2026").as_deref(), Some("2026-10-03"));
        assert_eq!(
            normalize_date("Oct 03, 2026").as_deref(),
            Some("2026-10-03")
        );
        assert_eq!(normalize_date("31/02/2026"), None);
        assert_eq!(normalize_date("not a date"), None);

        assert_eq!(normalize_time("02:14").as_deref(), Some("02:14:00"));
        assert_eq!(normalize_time("2:14 PM").as_deref(), Some("14:14:00"));
        assert_eq!(normalize_time("12:05 AM").as_deref(), Some("00:05:00"));
        assert_eq!(normalize_time("12:05 PM").as_deref(), Some("12:05:00"));
        assert_eq!(normalize_time("25:00"), None);
        assert_eq!(normalize_time("noon"), None);
    }

    #[test]
    fn sanitizes_upi_ids_and_long_digits() {
        assert_eq!(
            sanitize_merchant("UPI/23910293/Blinkit/842.00/Payment to Blinkit"),
            "UPI/••••/Blinkit/842.00/Payment to Blinkit"
        );
        assert_eq!(sanitize_merchant("ramesh@okaxis"), "[redacted]");
        assert_eq!(sanitize_merchant("  "), "Unknown merchant");
        assert_eq!(sanitize_merchant("Account 123456789012"), "Account ••••");
    }

    #[test]
    fn maps_directions() {
        assert_eq!(parse_direction("Dr"), Direction::Debit);
        assert_eq!(parse_direction("deposit"), Direction::Credit);
        assert_eq!(parse_direction("reversal"), Direction::Refund);
        assert_eq!(parse_direction("IMPS"), Direction::Transfer);
        assert_eq!(parse_direction(""), Direction::Unknown);
    }
}
