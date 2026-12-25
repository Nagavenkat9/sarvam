mod common;

use std::time::Duration;

use brokeyou_server::config::AppConfig;
use common::mock::{tiny_wav_base64, MockSarvam};
use common::*;
use reqwest::multipart::{Form, Part};
use serde_json::{json, Value};

fn live_config(mock: &MockSarvam) -> AppConfig {
    AppConfig {
        sarvam_api_key: Some("test-key".to_string()),
        sarvam_api_base: mock.base_url.clone(),
        enable_voice_clone: true,
        enable_tamil: true,
        provider_max_retries: 0,
        ..AppConfig::for_tests()
    }
}

async fn start_call_with(
    server: &TestServer,
    session: &ParsedSession,
    language: &str,
    tone: &str,
    request_id: &str,
    hangup_enabled: bool,
) -> Resp {
    server
        .post(
            "/call/start",
            Some(&session.session_token),
            Some(json!({
                "session_id": session.session_id,
                "language": language,
                "tone": tone,
                "request_id": request_id,
                "hangup_enabled": hangup_enabled,
            })),
        )
        .await
}

fn pdf_form() -> Form {
    Form::new().part(
        "file",
        Part::bytes(b"%PDF-1.7\n1 0 obj\n".to_vec())
            .file_name("statement.pdf")
            .mime_str("application/pdf")
            .unwrap(),
    )
}

fn audio_form(session_id: &str) -> Form {
    Form::new().text("session_id", session_id.to_string()).part(
        "audio",
        Part::bytes(vec![1u8, 2, 3, 4, 5, 6])
            .file_name("answer.webm")
            .mime_str("audio/webm")
            .unwrap(),
    )
}

fn clone_form(adult: bool) -> Form {
    let mut form = Form::new()
        .part(
            "audio",
            Part::bytes(vec![1u8, 2, 3, 4, 5, 6, 7, 8])
                .file_name("voice.webm")
                .mime_str("audio/webm")
                .unwrap(),
        )
        .text("consent_confirmed", "true")
        .text("consent_version", "v1");
    if adult {
        form = form.text("adult_self_attested", "true");
    }
    form
}

// ---------------------------------------------------------------------------
// F14 — Tone control
// ---------------------------------------------------------------------------

#[tokio::test]
async fn tone_changes_wording_but_never_protected_facts() {
    let server = TestServer::start_default().await;
    for language in ["hinglish", "hindi", "telugu", "english"] {
        let gentle = ready_session(&server, &["txn_17"]).await;
        let playful = ready_session(&server, &["txn_17"]).await;
        let g = start_call(&server, &gentle, language, "gentle", "s1").await;
        let p = start_call(&server, &playful, language, "playful", "s1").await;
        assert_eq!(g.status, 200, "{language}");
        assert_eq!(p.status, 200, "{language}");
        let gq = g.json["roast_text"].as_str().unwrap();
        let pq = p.json["roast_text"].as_str().unwrap();
        assert_ne!(gq, pq, "{language}: gentle and playful wording must differ");
        for q in [gq, pq] {
            assert!(
                q.contains("₹842"),
                "{language}: amount must be protected: {q}"
            );
            assert!(
                q.contains("Blinkit Commerce"),
                "{language}: merchant must be protected: {q}"
            );
        }
        // Feedback also differs by tone for the same classification.
        let gr = turn(
            &server,
            &gentle,
            g.json["turn_id"].as_str().unwrap(),
            "t1",
            "respond",
            Some("I needed my medicines"),
            Some("essential"),
        )
        .await;
        let pr = turn(
            &server,
            &playful,
            p.json["turn_id"].as_str().unwrap(),
            "t1",
            "respond",
            Some("I needed my medicines"),
            Some("essential"),
        )
        .await;
        assert_eq!(gr.status, 200);
        assert_eq!(pr.status, 200);
        assert_ne!(
            gr.json["reply_text"], pr.json["reply_text"],
            "{language}: gentle and playful feedback must differ"
        );
    }
}

#[tokio::test]
async fn tone_is_passed_to_tts_voice_settings() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let gentle = ready_session(&server, &["txn_17"]).await;
    let playful = ready_session(&server, &["txn_17"]).await;
    assert_eq!(
        start_call(&server, &gentle, "english", "gentle", "s1")
            .await
            .status,
        200
    );
    assert_eq!(
        start_call(&server, &playful, "english", "playful", "s1")
            .await
            .status,
        200
    );
    let tts = mock.requests_to("/text-to-speech");
    assert_eq!(tts.len(), 2);
    let gentle_body: Value = serde_json::from_str(&tts[0].body).unwrap();
    let playful_body: Value = serde_json::from_str(&tts[1].body).unwrap();
    assert_eq!(gentle_body["pace"], 0.92);
    assert_eq!(playful_body["pace"], 1.05);
    assert_eq!(gentle_body["model"], "bulbul:v4-flash");
    assert_eq!(gentle_body["speaker"], "simran_en_customer");
    assert_eq!(gentle_body["language_code"], "en-IN");
    assert_eq!(gentle_body["output_audio_codec"], "wav");
}

// ---------------------------------------------------------------------------
// F05 — Excuse-O-Meter 2.0, override, optional hang-up
// ---------------------------------------------------------------------------

#[tokio::test]
async fn local_rubric_assessment_is_separate_from_user_classification() {
    let server = TestServer::start_default().await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    let res = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I needed my medicines from the pharmacy"),
        Some("impulse"),
    )
    .await;
    assert_eq!(res.status, 200);
    // Rubric reads the words as essential; the user's own classification is impulse.
    assert_eq!(res.json["assessment"]["label"], "essential");
    assert_eq!(res.json["assessment"]["source"], "rubric");
    assert!(res.json["assessment"]["confidence"].is_null());
    assert_eq!(res.json["user_classification"], "impulse");
    assert_eq!(res.json["strikes_total"], 1);
    let autopsy = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy.status, 200);
    // Totals follow the user's classification, not the rubric.
    assert_eq!(autopsy.json["confirmed_impulse_paise"], 84200);
    assert_eq!(autopsy.json["confirmed_discretionary_paise"], 84200);
}

#[tokio::test]
async fn prism_is_used_when_live_and_rubric_is_the_fallback() {
    let mock = MockSarvam::start().await;
    mock.set(|b| {
        b.prism_choice = "planned".to_string();
        b.prism_confidence = 0.9;
    });
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    let res = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I decided last week to buy it"),
        Some("planned"),
    )
    .await;
    assert_eq!(res.status, 200);
    assert_eq!(res.json["assessment"]["label"], "planned");
    assert_eq!(res.json["assessment"]["source"], "prism");
    assert_eq!(res.json["assessment"]["confidence"], 0.9);
    assert!(res.json["assessment"]["reason"]
        .as_str()
        .unwrap()
        .contains("Sarvam Prism"));
    let prism_reqs = mock.requests_to("/v2/systemone");
    assert_eq!(prism_reqs.len(), 1);
    assert_eq!(prism_reqs[0].api_key.as_deref(), Some("test-key"));
    let body: Value = serde_json::from_str(&prism_reqs[0].body).unwrap();
    assert_eq!(body["model"], "sarvam-prism");
    assert_eq!(
        body["state"]["user_explanation"],
        "I decided last week to buy it"
    );
    assert_eq!(body["state"]["transaction"]["merchant"], "Blinkit Commerce");
    assert_eq!(body["questions"]["classification"]["type"], "choice");
    assert!(body["questions"]["classification"]["criteria"]["impulse"].is_string());

    // Prism outage falls back to the local rubric (no fake score, no error).
    mock.set(|b| b.fail_prism = true);
    let session2 = ready_session(&server, &["txn_17"]).await;
    let start2 = start_call(&server, &session2, "english", "playful", "s1").await;
    let res2 = turn(
        &server,
        &session2,
        start2.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I needed my medicines"),
        Some("essential"),
    )
    .await;
    assert_eq!(res2.status, 200);
    assert_eq!(res2.json["assessment"]["source"], "rubric");
    assert_eq!(res2.json["assessment"]["label"], "essential");
    assert!(res2.json["assessment"]["confidence"].is_null());
}

#[tokio::test]
async fn prism_low_confidence_is_treated_as_uncertain() {
    let mock = MockSarvam::start().await;
    mock.set(|b| {
        b.prism_choice = "impulse".to_string();
        b.prism_confidence = 0.2;
    });
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    let res = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("hmm not sure"),
        Some("uncertain"),
    )
    .await;
    assert_eq!(res.status, 200);
    assert_eq!(res.json["assessment"]["label"], "uncertain");
    assert_eq!(res.json["assessment"]["source"], "prism");
    assert_eq!(res.json["assessment"]["confidence"], 0.2);
}

#[tokio::test]
async fn override_classification_updates_totals_and_validates() {
    let server = TestServer::start_default().await;
    let session = create_session(&server, "hostel_late_night").await;
    let review = review(
        &server,
        &session,
        review_payload(
            &session.transactions,
            &ReviewOpts {
                targets: &["txn_17", "txn_10"],
                classify: &[("txn_17", "impulse"), ("txn_10", "discretionary")],
                ..Default::default()
            },
        ),
    )
    .await;
    assert_eq!(review.status, 200);

    // Not allowed before the call starts.
    let early = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_17/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "essential"})),
        )
        .await;
    assert_eq!(early.status, 409);
    assert_eq!(early.code(), "INVALID_STATE");

    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);

    let override1 = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_17/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "essential"})),
        )
        .await;
    assert_eq!(override1.status, 200);
    assert_eq!(override1.json["transaction"]["classification"], "essential");
    assert_eq!(
        override1.json["transaction"]["source"]["origin"],
        "user_corrected"
    );
    assert_eq!(override1.json["confirmed_discretionary_paise"], 129900);
    assert_eq!(override1.json["confirmed_impulse_paise"], 0);

    let override2 = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_10/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "impulse"})),
        )
        .await;
    assert_eq!(override2.status, 200);
    assert_eq!(override2.json["confirmed_discretionary_paise"], 129900);
    assert_eq!(override2.json["confirmed_impulse_paise"], 129900);

    // Non-debit rows, unknown rows and bad payloads are refused.
    let refund = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_12/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "impulse"})),
        )
        .await;
    assert_eq!(refund.status, 422);
    assert_eq!(refund.code(), "INVALID_OVERRIDE");

    let unknown = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_99/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "impulse"})),
        )
        .await;
    assert_eq!(unknown.status, 404);

    let bad = server
        .patch(
            &format!(
                "/session/{}/transactions/txn_17/classification",
                session.session_id
            ),
            Some(&session.session_token),
            Some(json!({"classification": "waste"})),
        )
        .await;
    assert_eq!(bad.status, 422);
    assert_eq!(bad.code(), "INVALID_OVERRIDE");
}

#[tokio::test]
async fn hangup_is_off_by_default_and_only_counts_self_confirmed_impulses() {
    let server = TestServer::start_default().await;
    let session = ready_session(&server, &["txn_17", "txn_10", "txn_14"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);
    let r1 = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r1.json["strikes_total"], 1);
    assert_eq!(r1.json["hung_up"], false);
    assert_eq!(r1.json["call_ended"], false);
    let r2 = turn(
        &server,
        &session,
        r1.json["next"]["turn_id"].as_str().unwrap(),
        "t2",
        "respond",
        Some("I wanted it again"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r2.json["strikes_total"], 2);
    assert_eq!(r2.json["hung_up"], false);
    assert_eq!(r2.json["call_ended"], false);
    assert!(r2.json["next"].is_object());

    // Essential / uncertain / skip never add strikes.
    let other = ready_session(&server, &["txn_17", "txn_10"]).await;
    let s2 = start_call(&server, &other, "english", "playful", "s1").await;
    let e1 = turn(
        &server,
        &other,
        s2.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I needed my medicines"),
        Some("essential"),
    )
    .await;
    assert_eq!(e1.json["strikes_total"], 0);
    let e2 = turn(
        &server,
        &other,
        e1.json["next"]["turn_id"].as_str().unwrap(),
        "t2",
        "skip",
        None,
        None,
    )
    .await;
    assert_eq!(e2.json["strikes_total"], 0);
    assert_eq!(e2.json["hung_up"], false);
}

#[tokio::test]
async fn hangup_enabled_triggers_after_two_confirmed_impulses() {
    let server = TestServer::start_default().await;
    let session = ready_session(&server, &["txn_17", "txn_10", "txn_14"]).await;
    let start = start_call_with(&server, &session, "english", "playful", "s1", true).await;
    assert_eq!(start.status, 200);
    let r1 = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r1.json["strikes_total"], 1);
    assert_eq!(r1.json["hung_up"], false);
    assert_eq!(r1.json["call_ended"], false);
    let r2 = turn(
        &server,
        &session,
        r1.json["next"]["turn_id"].as_str().unwrap(),
        "t2",
        "respond",
        Some("I wanted it again"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r2.status, 200);
    assert_eq!(r2.json["strikes_total"], 2);
    assert_eq!(r2.json["hung_up"], true);
    assert_eq!(r2.json["call_ended"], true);
    assert!(r2.json["next"].is_null());
    assert!(r2.json["reply_text"]
        .as_str()
        .unwrap()
        .contains("dramatically hanging up"));

    // Terminal: no new turns; the summary is still available.
    let after = turn(
        &server,
        &session,
        r1.json["next"]["turn_id"].as_str().unwrap(),
        "t3",
        "skip",
        None,
        None,
    )
    .await;
    assert_eq!(after.status, 409);
    assert_eq!(after.code(), "CALL_ENDED");
    let autopsy = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy.status, 200);
    assert_eq!(autopsy.json["confirmed_impulse_paise"], 84200 + 129900);
}

// ---------------------------------------------------------------------------
// F06 — Languages (Tamil conditional, Mayura translation helper)
// ---------------------------------------------------------------------------

#[tokio::test]
async fn tamil_is_disabled_by_default_and_enabled_by_flag() {
    let local = TestServer::start_default().await;
    let health = local.get("/health").await;
    assert_eq!(
        health.json["languages"],
        json!(["hinglish", "hindi", "telugu", "english"])
    );
    let session = ready_session(&local, &["txn_17"]).await;
    let refused = start_call(&local, &session, "tamil", "playful", "s1").await;
    assert_eq!(refused.status, 422);
    assert_eq!(refused.code(), "UNSUPPORTED_LANGUAGE");

    let enabled = TestServer::start(AppConfig {
        enable_tamil: true,
        ..AppConfig::for_tests()
    })
    .await;
    let health = enabled.get("/health").await;
    assert_eq!(
        health.json["languages"],
        json!(["hinglish", "hindi", "telugu", "english", "tamil"])
    );
    let session = ready_session(&enabled, &["txn_17"]).await;
    let start = start_call(&enabled, &session, "tamil", "playful", "s1").await;
    assert_eq!(start.status, 200);
    let question = start.json["roast_text"].as_str().unwrap();
    assert!(question.contains("₹842"));
    assert!(question.contains("Blinkit Commerce"));
    assert!(question.contains("திட்டமிட்ட"));
    let res = turn(
        &enabled,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(res.status, 200);
    assert!(res.json["reply_text"]
        .as_str()
        .unwrap()
        .contains("உணர்ச்சிவசப்பட்ட"));
    let autopsy = enabled
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy.status, 200);
    assert!(autopsy.json["habit_options"]
        .as_array()
        .unwrap()
        .iter()
        .any(|h| h.as_str().unwrap().contains("உணவு")));
}

#[tokio::test]
async fn translate_helper_guards_numbers_and_uses_mayura_when_live() {
    let local = TestServer::start_default().await;
    let session = ready_session(&local, &["txn_17"]).await;
    let ok = local
        .post(
            &format!("/session/{}/translate", session.session_id),
            Some(&session.session_token),
            Some(json!({"text": "Limit late-night delivery to twice a month", "target_language": "hindi"})),
        )
        .await;
    assert_eq!(ok.status, 503);
    assert_eq!(ok.code(), "PROVIDER_UNAVAILABLE");

    let unsafe_text = local
        .post(
            &format!("/session/{}/translate", session.session_id),
            Some(&session.session_token),
            Some(json!({"text": "Limit delivery to 2 times a month", "target_language": "hindi"})),
        )
        .await;
    assert_eq!(unsafe_text.status, 422);
    assert_eq!(unsafe_text.code(), "TRANSLATION_UNSAFE");

    let empty = local
        .post(
            &format!("/session/{}/translate", session.session_id),
            Some(&session.session_token),
            Some(json!({"text": "   ", "target_language": "hindi"})),
        )
        .await;
    assert_eq!(empty.status, 422);

    let mock = MockSarvam::start().await;
    let live = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&live, &["txn_17"]).await;
    let res = live
        .post(
            &format!("/session/{}/translate", session.session_id),
            Some(&session.session_token),
            Some(json!({"text": "Limit late-night delivery to twice a month", "target_language": "hindi"})),
        )
        .await;
    assert_eq!(res.status, 200);
    assert_eq!(res.json["provider"], "mayura");
    assert_eq!(res.json["target_language"], "hindi");
    assert_eq!(
        res.json["translated_text"],
        "सप्ताह में दो बार लेट-नाइट डिलीवरी"
    );
    let reqs = mock.requests_to("/translate");
    assert_eq!(reqs.len(), 1);
    assert_eq!(reqs[0].api_key.as_deref(), Some("test-key"));
    let body: Value = serde_json::from_str(&reqs[0].body).unwrap();
    assert_eq!(body["model"], "mayura:v1");
    assert_eq!(body["target_language_code"], "hi-IN");
    assert_eq!(body["source_language_code"], "auto");
    assert_eq!(body["mode"], "modern-colloquial");
}

// ---------------------------------------------------------------------------
// F02 — Upload & grounding via Document AI Extract
// ---------------------------------------------------------------------------

#[tokio::test]
async fn upload_extracts_transactions_via_document_ai() {
    let mock = MockSarvam::start().await;
    mock.set(|b| b.extract_running_polls = 1);
    let server = TestServer::start(live_config(&mock)).await;
    let res = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(res.status, 200, "{}", res.json);
    assert_eq!(res.json["status"], "review");
    assert_eq!(res.json["extraction_source"], "sarvam-vision");
    let txns = res.json["transactions"].as_array().unwrap();
    assert_eq!(txns.len(), 3);
    let first = &txns[0];
    assert_eq!(first["id"], "txn_01");
    assert_eq!(first["merchant"], "Blinkit Commerce");
    assert_eq!(first["amount_paise"], 84200);
    assert_eq!(first["timestamp"], "2026-12-18T02:14:00+05:30");
    assert_eq!(first["date_local"], "2026-12-18");
    assert_eq!(first["direction"], "debit");
    assert_eq!(first["classification"], "uncertain");
    assert_eq!(first["confirmed"], false);
    assert_eq!(first["source"]["origin"], "extracted");
    assert_eq!(txns[2]["direction"], "refund");
    assert_eq!(
        res.json["statement_period"],
        json!({"start": "2026-11-26", "end": "2026-12-25"})
    );
    assert!(!res.json["warnings"].as_array().unwrap().is_empty());

    // The extraction job was created, polled (running -> completed) and fetched.
    let creates = mock.requests_to("/doc-ai/v1/job/extract");
    assert_eq!(creates.len(), 1);
    assert_eq!(creates[0].api_key.as_deref(), Some("test-key"));
    assert!(creates[0].body.contains("schema"));
    assert!(creates[0].body.contains("en-IN"));
    assert!(creates[0].body.contains("output_format"));
    let statuses = mock.requests_to("/doc-ai/v1/job/job_test_1/status");
    assert_eq!(statuses.len(), 2);
    let results = mock.requests_to("/doc-ai/v1/job/job_test_1/results");
    assert_eq!(results.len(), 1);

    // Extracted rows still require review before a call.
    let session = ParsedSession {
        session_id: res.json["session_id"].as_str().unwrap().to_string(),
        session_token: res.json["session_token"].as_str().unwrap().to_string(),
        transactions: txns.clone(),
        statement_period: res.json["statement_period"].clone(),
    };
    let early = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(early.status, 409);
    assert_eq!(early.code(), "REVIEW_REQUIRED");
}

#[tokio::test]
async fn upload_maps_unreadable_and_provider_failures_honestly() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;

    // Unreadable document -> 422.
    mock.set(|b| b.extract_result = json!({"transactions": []}));
    let unreadable = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(unreadable.status, 422);
    assert_eq!(unreadable.code(), "UNREADABLE_STATEMENT");

    // Provider outage -> 503 (not 422).
    mock.set(|b| {
        b.fail_extract = true;
        b.fail_extract_status = 500;
    });
    let outage = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(outage.status, 503);
    assert_eq!(outage.code(), "PROVIDER_UNAVAILABLE");
    assert_eq!(outage.json["error"]["retryable"], true);

    // Bad key -> 503, not retryable, no secret leaked.
    mock.set(|b| b.fail_extract_status = 401);
    let auth = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(auth.status, 503);
    assert_eq!(auth.json["error"]["retryable"], false);
    assert!(!auth.json.to_string().contains("test-key"));

    // Rate limit -> 429.
    mock.set(|b| b.fail_extract_status = 429);
    let limited = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(limited.status, 429);
    assert_eq!(limited.code(), "RATE_LIMITED");

    // Provider rejects the file -> 422.
    mock.set(|b| b.fail_extract_status = 400);
    let rejected = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(rejected.status, 422);
    assert_eq!(rejected.code(), "UNREADABLE_STATEMENT");

    // Invalid file types are refused before any provider call.
    mock.set(|b| {
        b.fail_extract = false;
        b.fail_extract_status = 500;
    });
    mock.clear_requests();
    let text = Form::new().part(
        "file",
        Part::bytes(b"hello".to_vec())
            .file_name("notes.txt")
            .mime_str("text/plain")
            .unwrap(),
    );
    let bad_type = server.send_multipart("/parse-statement", None, text).await;
    assert_eq!(bad_type.status, 415);
    assert!(mock.requests_to("/doc-ai").is_empty());
}

#[tokio::test]
async fn upload_is_rate_limited_before_paid_provider_calls() {
    let mock = MockSarvam::start().await;
    let config = AppConfig {
        rate_limit_max_sessions: 1,
        ..live_config(&mock)
    };
    let server = TestServer::start(config).await;
    let first = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(first.status, 200);
    let second = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(second.status, 429);
    assert_eq!(second.code(), "RATE_LIMITED");
    assert_eq!(mock.requests_to("/doc-ai/v1/job/extract").len(), 1);
}

// ---------------------------------------------------------------------------
// F07 — Audio on calls and redacted export clip
// ---------------------------------------------------------------------------

#[tokio::test]
async fn call_audio_is_synthesized_when_live_and_falls_back_to_captions() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17", "txn_10"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);
    let audio = &start.json["audio"];
    assert_eq!(audio["mime"], "audio/wav");
    assert_eq!(audio["duration_ms"], 500);
    assert!(!audio["base64"].as_str().unwrap().is_empty());

    let r1 = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r1.status, 200);
    assert_eq!(r1.json["audio"]["mime"], "audio/wav");
    assert_eq!(r1.json["next"]["audio"]["mime"], "audio/wav");

    // TTS outage: the call still works, captions only.
    mock.set(|b| b.fail_tts = true);
    let session2 = ready_session(&server, &["txn_17"]).await;
    let start2 = start_call(&server, &session2, "english", "playful", "s1").await;
    assert_eq!(start2.status, 200);
    assert!(start2.json["audio"].is_null());
    let r2 = turn(
        &server,
        &session2,
        start2.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(r2.status, 200);
    assert!(r2.json["audio"].is_null());
    assert_eq!(r2.json["call_ended"], true);
}

#[tokio::test]
async fn export_audio_is_preset_redacted_short_and_cached() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    let done = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    assert_eq!(done.status, 200);
    mock.clear_requests();

    let autopsy = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy.status, 200);
    let export = &autopsy.json["export_audio"];
    assert_eq!(export["mime"], "audio/wav");
    assert_eq!(export["duration_ms"], 500);
    assert!(!export["base64"].as_str().unwrap().is_empty());

    let tts = mock.requests_to("/text-to-speech");
    assert_eq!(tts.len(), 1);
    let body: Value = serde_json::from_str(&tts[0].body).unwrap();
    let text = body["text"].as_str().unwrap();
    assert!(text.contains("₹842"));
    assert!(text.contains("Blinkit Commerce"));
    assert!(text.contains("18 December"));
    assert!(!text.contains("02:14"));
    assert!(!text.contains("UPI"));
    assert_eq!(body["speaker"], "simran_en_customer");
    assert_eq!(body["model"], "bulbul:v4-flash");

    // Second read is cached: no additional paid TTS call.
    let again = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(again.status, 200);
    assert_eq!(mock.requests_to("/text-to-speech").len(), 1);

    // No confirmed impulse -> no export audio and no TTS call.
    mock.clear_requests();
    let session2 = ready_session(&server, &["txn_17"]).await;
    let s2 = start_call(&server, &session2, "english", "playful", "s1").await;
    let _ = turn(
        &server,
        &session2,
        s2.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I needed my medicines"),
        Some("essential"),
    )
    .await;
    mock.clear_requests();
    let autopsy2 = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session2.session_id),
            Some(&session2.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy2.status, 200);
    assert!(autopsy2.json["export_audio"].is_null());
    assert!(mock.requests_to("/text-to-speech").is_empty());
}

#[tokio::test]
async fn export_audio_longer_than_15_seconds_is_omitted() {
    let mock = MockSarvam::start().await;
    mock.set(|b| b.tts_duration_ms = 20_000);
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    let _ = turn(
        &server,
        &session,
        start.json["turn_id"].as_str().unwrap(),
        "t1",
        "respond",
        Some("I wanted it"),
        Some("impulse"),
    )
    .await;
    let autopsy = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(autopsy.status, 200);
    assert!(autopsy.json["export_audio"].is_null());
}

// ---------------------------------------------------------------------------
// F03 — Voice cloning (consent, provider flow, deletion)
// ---------------------------------------------------------------------------

#[tokio::test]
async fn clone_flow_uses_provider_and_deletes_voice_on_switch_and_delete() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = create_session(&server, "hostel_late_night").await;

    let cloned = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(cloned.status, 200, "{}", cloned.json);
    assert_eq!(cloned.json["voice_mode"], "clone");
    assert_eq!(cloned.json["clone_available"], true);
    assert!(!cloned.json.to_string().contains("svc-test-voice-1"));
    let creates = mock.requests_to("/voices/create");
    assert_eq!(creates.len(), 1);
    assert_eq!(creates[0].api_key.as_deref(), Some("test-key"));
    assert!(creates[0].body.contains("remove_background_noise"));
    assert!(creates[0].body.contains("hi-IN"));

    // Switching back to a preset (before the call) deletes the cloned voice.
    let preset = server
        .post(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            Some(json!({"persona": "future_you"})),
        )
        .await;
    assert_eq!(preset.status, 200);
    assert_eq!(preset.json["voice_mode"], "preset");
    let deletes = mock.requests_to("/voices/delete/");
    assert_eq!(deletes.len(), 1);
    assert!(deletes[0].path.ends_with("/voices/delete/svc-test-voice-1"));

    // Clone again, review, then start the call: cloned voice is used for TTS.
    let cloned2 = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(cloned2.status, 200);
    let review = review(
        &server,
        &session,
        review_payload(
            &session.transactions,
            &ReviewOpts {
                targets: &["txn_17"],
                ..Default::default()
            },
        ),
    )
    .await;
    assert_eq!(review.status, 200);
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);
    assert_eq!(start.json["audio"]["mime"], "audio/wav");
    let clone_tts = mock.requests_to("/voices/clone");
    assert_eq!(clone_tts.len(), 1);
    assert!(clone_tts[0].body.contains("svc-test-voice-1"));
    assert!(mock.requests_to("/text-to-speech").is_empty());

    // Voice cannot be changed mid-call.
    let mid_call = server
        .post(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            Some(json!({"persona": "future_you"})),
        )
        .await;
    assert_eq!(mid_call.status, 409);

    // Delete the session: provider voice is deleted and reported.
    let deleted = server
        .delete(
            &format!("/session/{}", session.session_id),
            Some(&session.session_token),
        )
        .await;
    assert_eq!(deleted.status, 200);
    assert_eq!(deleted.json["provider_cleanup"], "deleted");
    assert_eq!(mock.requests_to("/voices/delete/").len(), 2);
}

#[tokio::test]
async fn clone_rejections_and_disabled_flag_are_honest() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = create_session(&server, "hostel_late_night").await;

    // Provider rejects the clip quality -> 422 CLONE_REJECTED.
    mock.set(|b| b.fail_clone = true);
    let rejected = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(rejected.status, 422);
    assert_eq!(rejected.code(), "CLONE_REJECTED");

    // Missing adult self-attestation -> 400 CONSENT_REQUIRED.
    let no_adult = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(false),
        )
        .await;
    assert_eq!(no_adult.status, 400);
    assert_eq!(no_adult.code(), "CONSENT_REQUIRED");

    // Flag off even with a key -> 503 CLONE_UNAVAILABLE.
    let mock2 = MockSarvam::start().await;
    let config = AppConfig {
        enable_voice_clone: false,
        ..live_config(&mock2)
    };
    let server2 = TestServer::start(config).await;
    let health = server2.get("/health").await;
    assert_eq!(health.json["mode"], "sarvam");
    assert_eq!(health.json["providers"]["clone"], false);
    assert_eq!(health.json["providers"]["tts"], true);
    let session2 = create_session(&server2, "hostel_late_night").await;
    let disabled = server2
        .send_multipart(
            &format!("/session/{}/voice", session2.session_id),
            Some(&session2.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(disabled.status, 503);
    assert_eq!(disabled.code(), "CLONE_UNAVAILABLE");
    assert!(mock2.requests_to("/voices/create").is_empty());
}

#[tokio::test]
async fn delete_reports_failed_when_provider_voice_deletion_fails() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = create_session(&server, "hostel_late_night").await;
    let cloned = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(cloned.status, 200);
    mock.set(|b| b.fail_delete = true);
    let deleted = server
        .delete(
            &format!("/session/{}", session.session_id),
            Some(&session.session_token),
        )
        .await;
    assert_eq!(deleted.status, 200);
    assert_eq!(deleted.json["provider_cleanup"], "failed");
}

// ---------------------------------------------------------------------------
// F15 — Privacy: cleanup statuses and expiry cleanup
// ---------------------------------------------------------------------------

#[tokio::test]
async fn delete_reports_pending_when_document_ai_was_used() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let res = server
        .send_multipart("/parse-statement", None, pdf_form())
        .await;
    assert_eq!(res.status, 200);
    let session_id = res.json["session_id"].as_str().unwrap().to_string();
    let token = res.json["session_token"].as_str().unwrap().to_string();
    let txns = res.json["transactions"].as_array().unwrap().clone();
    let session = ParsedSession {
        session_id,
        session_token: token,
        transactions: txns,
        statement_period: res.json["statement_period"].clone(),
    };
    let review = review(
        &server,
        &session,
        review_payload(
            &session.transactions,
            &ReviewOpts {
                targets: &["txn_01"],
                ..Default::default()
            },
        ),
    )
    .await;
    assert_eq!(review.status, 200);
    let deleted = server
        .delete(
            &format!("/session/{}", session.session_id),
            Some(&session.session_token),
        )
        .await;
    assert_eq!(deleted.status, 200);
    assert_eq!(deleted.json["provider_cleanup"], "pending");
}

#[tokio::test]
async fn expiry_deletes_cloned_voice_from_provider() {
    let mock = MockSarvam::start().await;
    let config = AppConfig {
        session_idle: Duration::from_millis(80),
        session_absolute: Duration::from_secs(5),
        ..live_config(&mock)
    };
    let server = TestServer::start(config).await;
    let session = create_session(&server, "hostel_late_night").await;
    let cloned = server
        .send_multipart(
            &format!("/session/{}/voice", session.session_id),
            Some(&session.session_token),
            clone_form(true),
        )
        .await;
    assert_eq!(cloned.status, 200);
    tokio::time::sleep(Duration::from_millis(130)).await;
    let expired = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(expired.status, 410);
    let deletes = mock.requests_to("/voices/delete/");
    assert_eq!(deletes.len(), 1);
    assert!(deletes[0].path.ends_with("/svc-test-voice-1"));
}

// ---------------------------------------------------------------------------
// Provider adapter details: STT, retries, request shapes
// ---------------------------------------------------------------------------

#[tokio::test]
async fn stt_uses_saaras_v4_with_language_mode_and_keyterms() {
    let mock = MockSarvam::start().await;
    let server = TestServer::start(live_config(&mock)).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);
    let res = server
        .send_multipart(
            "/call/transcribe",
            Some(&session.session_token),
            audio_form(&session.session_id),
        )
        .await;
    assert_eq!(res.status, 200, "{}", res.json);
    assert_eq!(res.json["transcript"], "I needed my medicines");
    assert_eq!(res.json["language"], "english");
    let stt = mock.requests_to("/speech-to-text");
    assert_eq!(stt.len(), 1);
    assert_eq!(stt[0].api_key.as_deref(), Some("test-key"));
    assert!(stt[0].body.contains("saaras:v4"));
    assert!(stt[0].body.contains("transcribe"));
    assert!(stt[0].body.contains("en-IN"));
    assert!(stt[0].body.contains("keyterms"));
    assert!(stt[0].body.contains("Blinkit Commerce"));

    // Hinglish uses codemix mode without a forced language code.
    let session2 = ready_session(&server, &["txn_17"]).await;
    let start2 = start_call(&server, &session2, "hinglish", "playful", "s1").await;
    assert_eq!(start2.status, 200);
    mock.clear_requests();
    let res2 = server
        .send_multipart(
            "/call/transcribe",
            Some(&session2.session_token),
            audio_form(&session2.session_id),
        )
        .await;
    assert_eq!(res2.status, 200);
    let stt2 = mock.requests_to("/speech-to-text");
    assert!(stt2[0].body.contains("codemix"));
    assert!(!stt2[0].body.contains("language_code"));

    // STT outage -> 503 with text fallback guidance.
    mock.set(|b| b.fail_stt = true);
    let down = server
        .send_multipart(
            "/call/transcribe",
            Some(&session.session_token),
            audio_form(&session.session_id),
        )
        .await;
    assert_eq!(down.status, 503);
    assert_eq!(down.code(), "PROVIDER_UNAVAILABLE");
}

#[tokio::test]
async fn provider_retries_transient_tts_failure_once() {
    let mock = MockSarvam::start().await;
    mock.set(|b| b.fail_tts_first_n = 1);
    let config = AppConfig {
        provider_max_retries: 1,
        ..live_config(&mock)
    };
    let server = TestServer::start(config).await;
    let session = ready_session(&server, &["txn_17"]).await;
    let start = start_call(&server, &session, "english", "playful", "s1").await;
    assert_eq!(start.status, 200);
    assert_eq!(start.json["audio"]["mime"], "audio/wav");
    assert_eq!(mock.requests_to("/text-to-speech").len(), 2);
}

#[tokio::test]
async fn wav_duration_is_parsed_from_base64_audio() {
    let b64 = tiny_wav_base64(1500);
    assert_eq!(brokeyou_server::provider::wav_duration_ms(&b64), Some(1500));
    assert_eq!(
        brokeyou_server::provider::wav_duration_ms("not-base64!!"),
        None
    );
}
