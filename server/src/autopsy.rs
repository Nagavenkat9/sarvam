// Autopsy totals (PRD Section 6.4) and the sanitized summary used by the
// result screen and F12. Confirmed discretionary total = included confirmed
// debit rows classified discretionary or impulse; confirmed impulse is a subset.
// Credits, refunds, transfers and excluded rows never count as spending.

use crate::money::sum_paise;
use crate::templates::get_pack;
use crate::types::{
    AutopsyResponse, Classification, Direction, Language, SanitizedTransaction, StatementPeriod,
    TransactionItem,
};

pub struct AutopsySource<'a> {
    pub transactions: &'a [TransactionItem],
    pub statement_period: Option<StatementPeriod>,
    pub language: Option<Language>,
}

/// Returns None only if the paise totals overflow i64 (never for valid limits).
pub fn compute_autopsy(source: &AutopsySource<'_>) -> Option<AutopsyResponse> {
    let included_debits: Vec<&TransactionItem> = source
        .transactions
        .iter()
        .filter(|t| t.confirmed && !t.excluded && t.direction == Direction::Debit)
        .collect();

    let discretionary: Vec<&TransactionItem> = included_debits
        .iter()
        .copied()
        .filter(|t| {
            matches!(
                t.classification,
                Classification::Discretionary | Classification::Impulse
            )
        })
        .collect();
    let impulse: Vec<&TransactionItem> = included_debits
        .iter()
        .copied()
        .filter(|t| t.classification == Classification::Impulse)
        .collect();

    let confirmed_discretionary_paise = sum_paise(discretionary.iter().map(|t| t.amount_paise))?;
    let confirmed_impulse_paise = sum_paise(impulse.iter().map(|t| t.amount_paise))?;

    // Highest confirmed impulse; stable ID tie-break. Never manufactured.
    let worst = impulse.iter().copied().max_by(|a, b| {
        a.amount_paise
            .cmp(&b.amount_paise)
            .then_with(|| b.id.cmp(&a.id))
    });

    let worst_txn = worst.map(|w| SanitizedTransaction {
        id: w.id.clone(),
        date_local: w.date_local.clone(),
        merchant: w.merchant.clone(),
        amount_paise: w.amount_paise,
        currency: "INR".to_string(),
        classification: w.classification,
    });

    let language = source.language.unwrap_or(Language::English);
    let habit_options = get_pack(language)
        .habit_options
        .iter()
        .map(|s| s.to_string())
        .collect();

    Some(AutopsyResponse {
        statement_period: source.statement_period.clone(),
        confirmed_discretionary_paise,
        confirmed_impulse_paise,
        worst_txn,
        reviewed_count: source.transactions.iter().filter(|t| t.confirmed).count(),
        habit_options,
        export_audio: None,
    })
}
