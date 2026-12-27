mod common;

use std::time::Duration;

use brokeyou_server::config::AppConfig;
use common::*;
use reqwest::multipart::{Form, Part};
use serde_json::json;

#[tokio::test]
async fn idle_sessions_expire_410_then_404_after_tombstone_ttl() {
    let config = AppConfig {
        session_idle: Duration::from_millis(80),
        session_absolute: Duration::from_secs(5),
        tombstone_ttl: Duration::from_millis(120),
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let session = create_session(&server, "hostel_late_night").await;
    tokio::time::sleep(Duration::from_millis(120)).await;

    let expired = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(expired.status, 410);
    assert_eq!(expired.code(), "SESSION_EXPIRED");
    assert_eq!(server.state.store.stats().0, 0);

    tokio::time::sleep(Duration::from_millis(160)).await;
    let forgotten = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(forgotten.status, 404);
}

#[tokio::test]
async fn absolute_expiry_even_when_active() {
    let config = AppConfig {
        session_idle: Duration::from_secs(5),
        session_absolute: Duration::from_millis(100),
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let session = create_session(&server, "hostel_late_night").await;
    tokio::time::sleep(Duration::from_millis(60)).await;
    // Activity refreshes the idle timer but cannot extend the absolute limit.
    let alive = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(alive.status, 409); // alive, just not reviewed yet
    tokio::time::sleep(Duration::from_millis(70)).await;
    let expired = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(expired.status, 410);
}

#[tokio::test]
async fn cleanup_timer_removes_expired_sessions() {
    let config = AppConfig {
        session_idle: Duration::from_millis(60),
        session_absolute: Duration::from_secs(5),
        cleanup_interval: Duration::from_millis(20),
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let cleanup = server.state.store.spawn_cleanup();
    let _ = create_session(&server, "hostel_late_night").await;
    assert_eq!(server.state.store.stats().0, 1);
    tokio::time::sleep(Duration::from_millis(160)).await;
    assert_eq!(server.state.store.stats().0, 0);
    assert_eq!(server.state.store.stats().1, 1);
    cleanup.abort();
}

#[tokio::test]
async fn rate_limit_new_sessions_per_ip() {
    let config = AppConfig {
        rate_limit_max_sessions: 2,
        rate_limit_window: Duration::from_secs(60),
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let _ = create_session(&server, "hostel_late_night").await;
    let _ = create_session(&server, "hostel_late_night").await;
    let third = server
        .post(
            "/parse-statement",
            None,
            Some(json!({ "sample_id": "hostel_late_night" })),
        )
        .await;
    assert_eq!(third.status, 429);
    assert_eq!(third.code(), "RATE_LIMITED");
    assert_eq!(third.json["error"]["retryable"], true);
}

#[tokio::test]
async fn capacity_limit_rejects_excess_sessions() {
    let config = AppConfig {
        max_sessions: 1,
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let _ = create_session(&server, "hostel_late_night").await;
    let second = server
        .post(
            "/parse-statement",
            None,
            Some(json!({ "sample_id": "weekend_impulse" })),
        )
        .await;
    assert_eq!(second.status, 429);
    assert_eq!(second.code(), "CAPACITY_EXCEEDED");
    assert_eq!(server.state.store.stats().0, 1);
}

#[tokio::test]
async fn delete_discards_session_and_reports_cleanup() {
    let server = TestServer::start_default().await;
    let session = ready_session(&server, &["txn_17"]).await;

    let deleted = server
        .delete(
            &format!("/session/{}", session.session_id),
            Some(&session.session_token),
        )
        .await;
    assert_eq!(deleted.status, 200);
    assert_eq!(
        deleted.json,
        json!({ "deleted": true, "provider_cleanup": "not_applicable" })
    );

    let after_delete = server
        .send(
            reqwest::Method::GET,
            &format!("/autopsy/{}", session.session_id),
            Some(&session.session_token),
            None,
        )
        .await;
    assert_eq!(after_delete.status, 404);

    let again = server
        .delete(
            &format!("/session/{}", session.session_id),
            Some(&session.session_token),
        )
        .await;
    assert_eq!(again.status, 404);
}

#[tokio::test]
async fn upload_valid_files_503_and_bad_files_refused() {
    let config = AppConfig {
        max_upload_bytes: 1024,
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;

    let upload = |bytes: Vec<u8>, name: &str, mime: &str| {
        Form::new().part(
            "file",
            Part::bytes(bytes)
                .file_name(name.to_string())
                .mime_str(mime)
                .unwrap(),
        )
    };

    let pdf = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(
                b"%PDF-1.7\n1 0 obj\n".to_vec(),
                "stmt.pdf",
                "application/pdf",
            ),
        )
        .await;
    assert_eq!(pdf.status, 503);
    assert_eq!(pdf.code(), "PROVIDER_UNAVAILABLE");
    assert_eq!(pdf.json["error"]["retryable"], true);

    let png = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(
                vec![0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0],
                "stmt.png",
                "image/png",
            ),
        )
        .await;
    assert_eq!(png.status, 503);

    let text = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(b"hello world".to_vec(), "notes.txt", "text/plain"),
        )
        .await;
    assert_eq!(text.status, 415);
    assert_eq!(text.code(), "UNSUPPORTED_MEDIA");

    let disguised = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(b"not a pdf".to_vec(), "fake.pdf", "application/pdf"),
        )
        .await;
    assert_eq!(disguised.status, 415);

    let empty = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(Vec::new(), "empty.pdf", "application/pdf"),
        )
        .await;
    assert_eq!(empty.status, 422);
    assert_eq!(empty.code(), "UNREADABLE_STATEMENT");

    let big = server
        .send_multipart(
            "/parse-statement",
            None,
            upload(vec![0x41; 2048], "big.pdf", "application/pdf"),
        )
        .await;
    assert_eq!(big.status, 413);
    assert_eq!(big.code(), "PAYLOAD_TOO_LARGE");

    let no_file = Form::new().text("other", "value");
    let missing = server
        .send_multipart("/parse-statement", None, no_file)
        .await;
    assert_eq!(missing.status, 400);
}

#[tokio::test]
async fn oversized_json_body_is_413() {
    let config = AppConfig {
        max_json_bytes: 200,
        ..AppConfig::for_tests()
    };
    let server = TestServer::start(config).await;
    let res = server
        .post(
            "/parse-statement",
            None,
            Some(json!({ "sample_id": "hostel_late_night", "padding": "x".repeat(500) })),
        )
        .await;
    assert_eq!(res.status, 413);
    assert_eq!(res.code(), "PAYLOAD_TOO_LARGE");
}

#[tokio::test]
async fn error_envelope_never_leaks_stack_traces() {
    let server = TestServer::start_default().await;
    let res = server
        .post(
            "/call/turn",
            Some(&"a".repeat(43)),
            Some(json!({
                "session_id": "sess_missing",
                "turn_id": "t",
                "request_id": "r",
                "action": "skip",
            })),
        )
        .await;
    assert_eq!(res.status, 404);
    let keys: Vec<&String> = res.json.as_object().unwrap().keys().collect();
    assert_eq!(keys.len(), 2);
    assert!(!res.json.to_string().to_lowercase().contains("stack"));
}
