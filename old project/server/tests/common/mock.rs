// Local mock of the documented Sarvam endpoints, used only by tests to verify
// the adapter request shapes, response parsing, retries and error mapping.
// It does not call the real Sarvam service.

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};

use axum::body::Bytes;
use axum::extract::{Path, State};
use axum::http::{HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use base64::Engine;
use serde_json::{json, Value};
use tokio::net::TcpListener;

#[derive(Debug, Clone)]
pub struct RecordedRequest {
    pub method: String,
    pub path: String,
    pub api_key: Option<String>,
    pub content_type: Option<String>,
    pub body: String,
}

#[derive(Debug, Clone)]
pub struct MockBehavior {
    pub fail_tts: bool,
    pub fail_prism: bool,
    pub fail_stt: bool,
    pub fail_clone: bool,
    pub fail_delete: bool,
    pub fail_translate: bool,
    pub fail_extract: bool,
    pub fail_extract_status: u16,
    pub extract_running_polls: usize,
    pub extract_result: Value,
    pub prism_choice: String,
    pub prism_confidence: f64,
    pub transcript: String,
    pub translation: String,
    pub voice_id: String,
    pub tts_duration_ms: u32,
    /// Fail the first N text-to-speech calls with 503 (for retry tests).
    pub fail_tts_first_n: usize,
}

impl Default for MockBehavior {
    fn default() -> Self {
        Self {
            fail_tts: false,
            fail_prism: false,
            fail_stt: false,
            fail_clone: false,
            fail_delete: false,
            fail_translate: false,
            fail_extract: false,
            fail_extract_status: 500,
            extract_running_polls: 0,
            extract_result: json!({
                "statement_period_start": "2026-11-26",
                "statement_period_end": "2026-12-25",
                "transactions": [
                    {"date": "2026-12-18", "time": "02:14:00", "merchant": "Blinkit Commerce", "amount": 842, "direction": "debit"},
                    {"date": "2026-12-06", "time": "14:45:00", "merchant": "Amazon", "amount": 1299, "direction": "debit"},
                    {"date": "2026-12-09", "time": "12:00:00", "merchant": "Amazon", "amount": 1299, "direction": "refund"}
                ]
            }),
            prism_choice: "impulse".to_string(),
            prism_confidence: 0.82,
            transcript: "I needed my medicines".to_string(),
            translation: "सप्ताह में दो बार लेट-नाइट डिलीवरी".to_string(),
            voice_id: "svc-test-voice-1".to_string(),
            tts_duration_ms: 500,
            fail_tts_first_n: 0,
        }
    }
}

pub struct MockState {
    pub behavior: Mutex<MockBehavior>,
    pub requests: Mutex<Vec<RecordedRequest>>,
    pub status_calls: AtomicUsize,
    pub tts_calls: AtomicUsize,
}

pub struct MockSarvam {
    pub base_url: String,
    pub state: Arc<MockState>,
    handle: tokio::task::JoinHandle<()>,
}

impl Drop for MockSarvam {
    fn drop(&mut self) {
        self.handle.abort();
    }
}

impl MockSarvam {
    pub async fn start() -> Self {
        let state = Arc::new(MockState {
            behavior: Mutex::new(MockBehavior::default()),
            requests: Mutex::new(Vec::new()),
            status_calls: AtomicUsize::new(0),
            tts_calls: AtomicUsize::new(0),
        });
        let app = Router::new()
            .route("/speech-to-text", post(stt))
            .route("/text-to-speech", post(tts))
            .route("/v2/systemone", post(prism))
            .route("/doc-ai/v1/job/extract", post(extract_create))
            .route("/doc-ai/v1/job/{job_id}/status", get(extract_status))
            .route("/doc-ai/v1/job/{job_id}/results", get(extract_results))
            .route("/voices/create", post(clone_create))
            .route("/voices/clone", post(clone_synth))
            .route("/voices/delete/{voice_id}", delete(clone_delete))
            .route("/translate", post(translate))
            .with_state(state.clone());
        let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind mock");
        let addr = listener.local_addr().expect("mock addr");
        let handle = tokio::spawn(async move {
            let _ = axum::serve(listener, app).await;
        });
        Self {
            base_url: format!("http://{addr}"),
            state,
            handle,
        }
    }

    pub fn set(&self, f: impl FnOnce(&mut MockBehavior)) {
        let mut guard = self.state.behavior.lock().unwrap();
        f(&mut guard);
    }

    pub fn requests(&self) -> Vec<RecordedRequest> {
        self.state.requests.lock().unwrap().clone()
    }

    pub fn requests_to(&self, path_prefix: &str) -> Vec<RecordedRequest> {
        self.requests()
            .into_iter()
            .filter(|r| r.path.starts_with(path_prefix))
            .collect()
    }

    pub fn clear_requests(&self) {
        self.state.requests.lock().unwrap().clear();
    }
}

fn record(state: &MockState, method: &str, path: &str, headers: &HeaderMap, body: &Bytes) {
    let api_key = headers
        .get("api-subscription-key")
        .and_then(|v| v.to_str().ok())
        .map(|s| s.to_string());
    let content_type = headers
        .get("content-type")
        .and_then(|v| v.to_str().ok())
        .map(|s| s.to_string());
    state.requests.lock().unwrap().push(RecordedRequest {
        method: method.to_string(),
        path: path.to_string(),
        api_key,
        content_type,
        body: String::from_utf8_lossy(body).to_string(),
    });
}

fn error_response(status: u16, code: &str) -> Response {
    let status = StatusCode::from_u16(status).unwrap_or(StatusCode::INTERNAL_SERVER_ERROR);
    (
        status,
        Json(json!({"error": {"code": code, "message": "mock failure", "request_id": "mock"}})),
    )
        .into_response()
}

pub fn tiny_wav_base64(duration_ms: u32) -> String {
    let sample_rate = 22050u32;
    let channels = 1u16;
    let bits = 16u16;
    let byte_rate = sample_rate * channels as u32 * (bits as u32 / 8);
    let data_size = byte_rate * duration_ms / 1000;
    let mut bytes = Vec::with_capacity(44 + data_size as usize);
    bytes.extend_from_slice(b"RIFF");
    bytes.extend_from_slice(&(36 + data_size).to_le_bytes());
    bytes.extend_from_slice(b"WAVE");
    bytes.extend_from_slice(b"fmt ");
    bytes.extend_from_slice(&16u32.to_le_bytes());
    bytes.extend_from_slice(&1u16.to_le_bytes());
    bytes.extend_from_slice(&channels.to_le_bytes());
    bytes.extend_from_slice(&sample_rate.to_le_bytes());
    bytes.extend_from_slice(&byte_rate.to_le_bytes());
    bytes.extend_from_slice(&(channels * bits / 8).to_le_bytes());
    bytes.extend_from_slice(&bits.to_le_bytes());
    bytes.extend_from_slice(b"data");
    bytes.extend_from_slice(&data_size.to_le_bytes());
    bytes.resize(44 + data_size as usize, 0);
    base64::engine::general_purpose::STANDARD.encode(bytes)
}

async fn stt(State(state): State<Arc<MockState>>, headers: HeaderMap, body: Bytes) -> Response {
    record(&state, "POST", "/speech-to-text", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_stt {
        return error_response(503, "model_overloaded");
    }
    Json(json!({
        "request_id": "mock-stt",
        "transcript": behavior.transcript,
        "language_code": "hi-IN"
    }))
    .into_response()
}

async fn tts(State(state): State<Arc<MockState>>, headers: HeaderMap, body: Bytes) -> Response {
    record(&state, "POST", "/text-to-speech", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    let call = state.tts_calls.fetch_add(1, Ordering::SeqCst);
    if behavior.fail_tts || call < behavior.fail_tts_first_n {
        return error_response(503, "model_overloaded");
    }
    Json(json!({
        "request_id": "mock-tts",
        "audios": [tiny_wav_base64(behavior.tts_duration_ms)]
    }))
    .into_response()
}

async fn prism(State(state): State<Arc<MockState>>, headers: HeaderMap, body: Bytes) -> Response {
    record(&state, "POST", "/v2/systemone", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_prism {
        return error_response(503, "model_overloaded");
    }
    let choice = behavior.prism_choice.clone();
    let confidence = behavior.prism_confidence;
    Json(json!({
        "model": "sarvam-prism",
        "answers": {
            "classification": {
                "type": "choice",
                "choice": choice,
                "confidence": confidence,
                "probabilities": { choice.clone(): confidence }
            }
        },
        "usage": {"input_tokens": 100, "output_tokens": 0}
    }))
    .into_response()
}

async fn extract_create(
    State(state): State<Arc<MockState>>,
    headers: HeaderMap,
    body: Bytes,
) -> Response {
    record(&state, "POST", "/doc-ai/v1/job/extract", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_extract {
        return error_response(behavior.fail_extract_status, "mock_extract_failure");
    }
    (
        StatusCode::CREATED,
        Json(json!({"job_id": "job_test_1", "status": "pending", "run_id": "run_test_1"})),
    )
        .into_response()
}

async fn extract_status(
    State(state): State<Arc<MockState>>,
    Path(job_id): Path<String>,
    headers: HeaderMap,
) -> Response {
    record(
        &state,
        "GET",
        &format!("/doc-ai/v1/job/{job_id}/status"),
        &headers,
        &Bytes::new(),
    );
    let behavior = state.behavior.lock().unwrap().clone();
    let call = state.status_calls.fetch_add(1, Ordering::SeqCst);
    let status = if call < behavior.extract_running_polls {
        "running"
    } else {
        "completed"
    };
    Json(json!({
        "status": status,
        "usage": {"pages_processed": 1, "pages_total": 1}
    }))
    .into_response()
}

async fn extract_results(
    State(state): State<Arc<MockState>>,
    Path(job_id): Path<String>,
    headers: HeaderMap,
) -> Response {
    record(
        &state,
        "GET",
        &format!("/doc-ai/v1/job/{job_id}/results"),
        &headers,
        &Bytes::new(),
    );
    let behavior = state.behavior.lock().unwrap().clone();
    Json(json!({
        "result": behavior.extract_result,
        "annotations": {},
        "usage": {"pages_total": 1, "pages_processed": 1, "pages_succeeded": 1, "pages_failed": 0}
    }))
    .into_response()
}

async fn clone_create(
    State(state): State<Arc<MockState>>,
    headers: HeaderMap,
    body: Bytes,
) -> Response {
    record(&state, "POST", "/voices/create", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_clone {
        return error_response(422, "VALIDATION_FAILED");
    }
    (
        StatusCode::CREATED,
        Json(json!({
            "status": "success",
            "data": {"voice_id": behavior.voice_id, "status": "saved", "reference_text": "mock", "background_noise_removed": true}
        })),
    )
        .into_response()
}

async fn clone_synth(
    State(state): State<Arc<MockState>>,
    headers: HeaderMap,
    body: Bytes,
) -> Response {
    record(&state, "POST", "/voices/clone", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_tts {
        return error_response(503, "model_overloaded");
    }
    Json(json!({
        "audio_b64": tiny_wav_base64(behavior.tts_duration_ms),
        "request_id": "mock-clone-tts"
    }))
    .into_response()
}

async fn clone_delete(
    State(state): State<Arc<MockState>>,
    Path(voice_id): Path<String>,
    headers: HeaderMap,
) -> Response {
    record(
        &state,
        "DELETE",
        &format!("/voices/delete/{voice_id}"),
        &headers,
        &Bytes::new(),
    );
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_delete {
        return error_response(500, "internal_server_error");
    }
    Json(json!({"deleted": true})).into_response()
}

async fn translate(
    State(state): State<Arc<MockState>>,
    headers: HeaderMap,
    body: Bytes,
) -> Response {
    record(&state, "POST", "/translate", &headers, &body);
    let behavior = state.behavior.lock().unwrap().clone();
    if behavior.fail_translate {
        return error_response(503, "model_overloaded");
    }
    Json(json!({"translated_text": behavior.translation})).into_response()
}
