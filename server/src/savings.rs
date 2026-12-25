// F12 — Rewrite Your 2027: deterministic savings arithmetic.
// monthly = floor(B * R / 10000); annual = monthly * 12; cap = B - monthly.
// Uses i128 for the intermediate product so it can never overflow.

use crate::money::MAX_BASELINE_PAISE;
use crate::types::{AssumptionSource, SavingsResult};

pub struct SavingsInput {
    pub monthly_discretionary_paise: i64,
    pub reduction_bps: i64,
    pub assumption_source: AssumptionSource,
    pub habit: String,
}

pub fn compute_savings(input: &SavingsInput) -> Result<SavingsResult, &'static str> {
    let baseline = input.monthly_discretionary_paise;
    let bps = input.reduction_bps;
    if !(0..=MAX_BASELINE_PAISE).contains(&baseline) {
        return Err("monthly_discretionary_paise out of range");
    }
    if !(0..=10000).contains(&bps) {
        return Err("reduction_bps out of range");
    }

    let b = baseline as i128;
    let r = bps as i128;
    let monthly = (b * r) / 10_000; // floor for nonnegative integers
    let annual = monthly * 12;
    let cap = b - monthly;

    Ok(SavingsResult {
        monthly_savings_paise: monthly as i64,
        annual_savings_paise: annual as i64,
        monthly_cap_paise: cap as i64,
        assumption_source: input.assumption_source,
        habit: input.habit.clone(),
    })
}
