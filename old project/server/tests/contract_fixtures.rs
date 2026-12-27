// Contract fixture tests: docs/contracts/examples.json must deserialize into
// the exact response shapes with no unknown fields.

use brokeyou_server::samples::load_samples;
use brokeyou_server::types::{
    AutopsyResponse, CallReply, SampleSummary, SavingsResult, TransactionItem, TurnResponse,
};
use serde::Deserialize;
use serde_json::Value;

const FIXTURES: &str = include_str!("../../docs/contracts/examples.json");

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct ProvidersFixture {
    vision: bool,
    stt: bool,
    tts: bool,
    prism: bool,
    mayura: bool,
    clone: bool,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct HealthFixture {
    status: String,
    version: String,
    features: Vec<String>,
    mode: String,
    providers: ProvidersFixture,
    languages: Vec<String>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct SamplesFixture {
    samples: Vec<SampleSummary>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct ErrorBody {
    code: String,
    message: String,
    retryable: bool,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct ErrorFixture {
    error: ErrorBody,
    request_id: String,
}

fn fixtures() -> Value {
    serde_json::from_str(FIXTURES).expect("examples.json must be valid JSON")
}

#[test]
fn health_fixture_matches_contract() {
    let root = fixtures();
    let health: HealthFixture = serde_json::from_value(root["health"].clone()).unwrap();
    assert_eq!(health.status, "ok");
    assert_eq!(health.version, "0.2.0");
    assert_eq!(
        health.features,
        vec![
            "F01", "F02", "F03", "F04", "F05", "F06", "F07", "F11", "F12", "F13", "F14", "F15",
            "F17"
        ]
    );
    assert_eq!(health.mode, "local-deterministic");
    assert!(!health.providers.vision);
    assert!(!health.providers.stt);
    assert!(!health.providers.tts);
    assert!(!health.providers.prism);
    assert!(!health.providers.mayura);
    assert!(!health.providers.clone);
    assert_eq!(
        health.languages,
        vec!["hinglish", "hindi", "telugu", "english"]
    );
}

#[test]
fn samples_fixture_matches_loaded_samples() {
    let root = fixtures();
    let fixture: SamplesFixture = serde_json::from_value(root["samples"].clone()).unwrap();
    let loaded: Vec<SampleSummary> = load_samples()
        .into_iter()
        .map(|s| SampleSummary {
            id: s.id,
            label: s.label,
            description: s.description,
        })
        .collect();
    assert_eq!(fixture.samples, loaded);
}

#[test]
fn transaction_item_fixture_round_trips() {
    let root = fixtures();
    let item: TransactionItem = serde_json::from_value(root["transaction_item"].clone()).unwrap();
    assert_eq!(item.id, "txn_17");
    assert_eq!(item.amount_paise, 84200);
    assert_eq!(item.currency, "INR");
    assert!(item.confirmed);
    assert_eq!(item.source.row_ref.as_deref(), Some("r17"));
    let back = serde_json::to_value(&item).unwrap();
    assert_eq!(back, root["transaction_item"]);
}

#[test]
fn call_reply_fixture_round_trips() {
    let root = fixtures();
    let reply: CallReply = serde_json::from_value(root["call_reply"].clone()).unwrap();
    assert_eq!(reply.round, 1);
    assert_eq!(reply.active_txn_id, "txn_17");
    assert!(reply.audio.is_none());
    assert_eq!(
        reply.roast_text,
        "₹842 at Blinkit Commerce on 18 December. Was that a planned purchase or an impulse?"
    );
    assert_eq!(serde_json::to_value(&reply).unwrap(), root["call_reply"]);
}

#[test]
fn turn_response_fixture_round_trips() {
    let root = fixtures();
    let turn: TurnResponse = serde_json::from_value(root["turn_response"].clone()).unwrap();
    assert_eq!(turn.assessment.label.as_str(), "discretionary");
    assert_eq!(turn.assessment.source.as_str(), "rubric");
    assert!(turn.assessment.confidence.is_none());
    assert_eq!(turn.user_classification.unwrap().as_str(), "impulse");
    assert!(!turn.call_ended);
    assert!(!turn.hung_up);
    assert_eq!(turn.strikes_total, 1);
    let next = turn.next.as_ref().expect("next reply");
    assert_eq!(next.round, 2);
    assert_eq!(next.active_txn_id, "txn_10");
    assert_eq!(serde_json::to_value(&turn).unwrap(), root["turn_response"]);
}

#[test]
fn autopsy_fixture_round_trips() {
    let root = fixtures();
    let autopsy: AutopsyResponse = serde_json::from_value(root["autopsy"].clone()).unwrap();
    assert_eq!(autopsy.confirmed_discretionary_paise, 275600);
    assert_eq!(autopsy.confirmed_impulse_paise, 145700);
    assert_eq!(autopsy.reviewed_count, 22);
    let worst = autopsy.worst_txn.as_ref().expect("worst txn");
    assert_eq!(worst.id, "txn_17");
    assert_eq!(worst.amount_paise, 84200);
    assert!(autopsy.export_audio.is_none());
    assert_eq!(serde_json::to_value(&autopsy).unwrap(), root["autopsy"]);
}

#[test]
fn savings_fixture_matches_prd_worked_example() {
    let root = fixtures();
    let savings: SavingsResult = serde_json::from_value(root["savings"].clone()).unwrap();
    assert_eq!(savings.monthly_savings_paise, 192800);
    assert_eq!(savings.annual_savings_paise, 2313600);
    assert_eq!(savings.monthly_cap_paise, 289200);
    assert_eq!(
        savings.assumption_source.as_str(),
        "statement_representative"
    );
    assert_eq!(serde_json::to_value(&savings).unwrap(), root["savings"]);
}

#[test]
fn error_fixture_matches_envelope() {
    let root = fixtures();
    let err: ErrorFixture = serde_json::from_value(root["error"].clone()).unwrap();
    assert_eq!(err.error.code, "UNKNOWN_SAMPLE");
    assert!(!err.error.message.is_empty());
    assert!(!err.error.retryable);
    assert!(err.request_id.starts_with("req_"));
    assert_eq!(err.request_id.len(), 20);
}
