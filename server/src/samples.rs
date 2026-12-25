// F01 — Synthetic samples. Embedded at compile time from /samples/*.json and
// validated at startup. No provider needed to load.

use crate::money::MAX_AMOUNT_PAISE;
use crate::schemas::{is_valid_date_string, is_valid_timestamp};
use crate::types::SampleDataset;

const HOSTEL_LATE_NIGHT: &str = include_str!("../../samples/hostel_late_night.json");
const WEEKEND_IMPULSE: &str = include_str!("../../samples/weekend_impulse.json");

pub fn load_samples() -> Vec<SampleDataset> {
    let raw = [HOSTEL_LATE_NIGHT, WEEKEND_IMPULSE];
    let mut datasets: Vec<SampleDataset> = Vec::new();
    for json in raw {
        let dataset: SampleDataset = serde_json::from_str(json)
            .unwrap_or_else(|e| panic!("Synthetic sample failed to parse: {e}"));
        validate_sample(&dataset);
        datasets.push(dataset);
    }
    datasets
}

fn validate_sample(dataset: &SampleDataset) {
    assert!(!dataset.id.is_empty(), "sample id must not be empty");
    assert!(
        dataset.transactions.len() <= 200,
        "sample {} has too many transactions",
        dataset.id
    );
    if let Some(start) = &dataset.statement_period.start {
        assert!(
            is_valid_date_string(start),
            "sample {} has invalid period start",
            dataset.id
        );
    }
    if let Some(end) = &dataset.statement_period.end {
        assert!(
            is_valid_date_string(end),
            "sample {} has invalid period end",
            dataset.id
        );
    }
    let mut seen = std::collections::HashSet::new();
    for t in &dataset.transactions {
        assert!(
            seen.insert(t.id.clone()),
            "sample {} has duplicate id {}",
            dataset.id,
            t.id
        );
        assert_eq!(
            t.currency, "INR",
            "sample {} has unsupported currency",
            dataset.id
        );
        assert!(
            (0..=MAX_AMOUNT_PAISE).contains(&t.amount_paise),
            "sample {} has out-of-range amount for {}",
            dataset.id,
            t.id
        );
        assert!(!t.confirmed, "sample rows must start unconfirmed");
        if let Some(ts) = &t.timestamp {
            assert!(
                is_valid_timestamp(ts),
                "sample {} has invalid timestamp for {}",
                dataset.id,
                t.id
            );
        }
        if let Some(d) = &t.date_local {
            assert!(
                is_valid_date_string(d),
                "sample {} has invalid date for {}",
                dataset.id,
                t.id
            );
        }
    }
}
