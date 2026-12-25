// Axum application: state, router, request dispatch, body helpers and the
// single JSON response/error envelope writer.

use std::net::SocketAddr;
use std::sync::Arc;
use std::time::{Duration, Instant};

use axum::body::{to_bytes, Body, Bytes};
use axum::extract::{ConnectInfo, Request, State};
use axum::http::{header, HeaderMap, HeaderValue, Method, StatusCode};
use axum::response::Response;
use axum::Router;
use serde::de::DeserializeOwned;
use serde_json::{json, Value};
use tower_http::cors::{AllowOrigin, CorsLayer};
use uuid::Uuid;

use crate::config::AppConfig;
use crate::error::{error_envelope, AppError};
use crate::handlers;
use crate::samples::load_samples;
use crate::store::SessionStore;
use crate::types::SampleDataset;

pub const API_VERSION: &str = "0.2.0";
pub const IMPLEMENTED_FEATURES: [&str; 13] = [
    "F01", "F02", "F03", "F04", "F05", "F06", "F07", "F11", "F12", "F13", "F14", "F15", "F17",
];

pub struct AppState {
    pub config: AppConfig,
    pub store: Arc<SessionStore>,
    pub samples: Vec<SampleDataset>,
}

pub struct Ctx {
    pub request_id: String,
    pub ip: String,
    pub headers: HeaderMap,
    pub method: Method,
    pub path: String,
}

impl Ctx {
    pub fn header(&self, name: &str) -> Option<&str> {
        self.headers.get(name).and_then(|v| v.to_str().ok())
    }

    pub fn auth_header(&self) -> Option<&str> {
        self.header("authorization")
    }
}

pub fn build_app(config: AppConfig) -> (Router, Arc<AppState>) {
    let state = Arc::new(AppState {
        store: Arc::new(SessionStore::new(config.clone())),
        samples: load_samples(),
        config,
    });
    let cors = build_cors(&state.config);
    let router = Router::new()
        .fallback(handle)
        .layer(cors)
        .with_state(state.clone());
    (router, state)
}

fn build_cors(config: &AppConfig) -> CorsLayer {
    let methods = [
        Method::GET,
        Method::POST,
        Method::PATCH,
        Method::DELETE,
        Method::OPTIONS,
    ];
    let headers = [header::AUTHORIZATION, header::CONTENT_TYPE];
    if config.cors_origins.iter().any(|o| o == "*") {
        CorsLayer::new()
            .allow_origin(tower_http::cors::Any)
            .allow_methods(methods)
            .allow_headers(headers)
    } else {
        let origins: Vec<HeaderValue> = config
            .cors_origins
            .iter()
            .filter_map(|o| o.parse::<HeaderValue>().ok())
            .collect();
        CorsLayer::new()
            .allow_origin(AllowOrigin::list(origins))
            .allow_methods(methods)
            .allow_headers(headers)
            .max_age(Duration::from_secs(600))
    }
}

fn client_ip(req: &Request, config: &AppConfig) -> String {
    if config.trust_proxy {
        if let Some(xff) = req
            .headers()
            .get("x-forwarded-for")
            .and_then(|v| v.to_str().ok())
        {
            if let Some(first) = xff.split(',').next().map(|s| s.trim()) {
                if !first.is_empty() {
                    return first.to_string();
                }
            }
        }
    }
    req.extensions()
        .get::<ConnectInfo<SocketAddr>>()
        .map(|ci| ci.0.ip().to_string())
        .unwrap_or_else(|| "unknown".to_string())
}

async fn handle(State(state): State<Arc<AppState>>, req: Request) -> Response {
    let started = Instant::now();
    let request_id = format!("req_{}", &Uuid::new_v4().simple().to_string()[..16]);
    let method = req.method().clone();
    let path = req.uri().path().to_string();
    let headers = req.headers().clone();
    let ip = client_ip(&req, &state.config);
    let (_parts, body) = req.into_parts();

    let ctx = Ctx {
        request_id: request_id.clone(),
        ip,
        headers,
        method: method.clone(),
        path,
    };

    let (route_name, result) = dispatch(&state, &ctx, body).await;
    let (status, payload) = match result {
        Ok(value) => (200u16, value),
        Err(err) => (err.status, error_envelope(&err, &request_id)),
    };

    let body_string = serde_json::to_string(&payload).unwrap_or_else(|_| {
        "{\"error\":{\"code\":\"INTERNAL\",\"message\":\"Something went wrong on the server.\",\"retryable\":true}}"
            .to_string()
    });

    let response = Response::builder()
        .status(StatusCode::from_u16(status).unwrap_or(StatusCode::INTERNAL_SERVER_ERROR))
        .header(header::CONTENT_TYPE, "application/json; charset=utf-8")
        .header(header::CACHE_CONTROL, "no-store")
        .header("x-content-type-options", "nosniff")
        .header("referrer-policy", "no-referrer")
        .header("x-request-id", &request_id)
        .body(Body::from(body_string))
        .unwrap_or_else(|_| Response::new(Body::empty()));

    if state.config.log_requests {
        println!(
            "{}",
            json!({
                "request_id": request_id,
                "method": method.as_str(),
                "route": route_name,
                "status": status,
                "duration_ms": started.elapsed().as_millis() as u64,
            })
        );
    }
    response
}

fn path_matches_any_route(segs: &[&str]) -> bool {
    matches!(
        segs,
        ["api", "v1", "health"]
            | ["api", "v1", "samples"]
            | ["api", "v1", "parse-statement"]
            | ["api", "v1", "call", "start"]
            | ["api", "v1", "call", "transcribe"]
            | ["api", "v1", "call", "turn"]
    ) || matches!(
        segs,
        ["api", "v1", "session", id, "review" | "voice" | "savings" | "translate"]
            if crate::schemas::is_valid_id(id)
    ) || matches!(
        segs,
        ["api", "v1", "session", id, "transactions", txn_id, "classification"]
            if crate::schemas::is_valid_id(id) && crate::schemas::is_valid_id(txn_id)
    ) || matches!(
        segs,
        ["api", "v1", "session", id] if crate::schemas::is_valid_id(id)
    ) || matches!(
        segs,
        ["api", "v1", "autopsy", id] if crate::schemas::is_valid_id(id)
    )
}

async fn dispatch(
    state: &Arc<AppState>,
    ctx: &Ctx,
    body: Body,
) -> (&'static str, Result<Value, AppError>) {
    let segs: Vec<&str> = ctx.path.trim_matches('/').split('/').collect();
    let method = ctx.method.as_str();

    match (method, segs.as_slice()) {
        ("GET", ["api", "v1", "health"]) => ("GET /api/v1/health", handlers::health(state)),
        ("GET", ["api", "v1", "samples"]) => ("GET /api/v1/samples", handlers::samples(state)),
        ("POST", ["api", "v1", "parse-statement"]) => (
            "POST /api/v1/parse-statement",
            handlers::parse_statement(state, ctx, body).await,
        ),
        ("PATCH", ["api", "v1", "session", id, "review"]) if crate::schemas::is_valid_id(id) => (
            "PATCH /api/v1/session/:id/review",
            handlers::review_session(state, ctx, id, body).await,
        ),
        ("POST", ["api", "v1", "session", id, "voice"]) if crate::schemas::is_valid_id(id) => (
            "POST /api/v1/session/:id/voice",
            handlers::set_voice(state, ctx, id, body).await,
        ),
        ("POST", ["api", "v1", "session", id, "savings"]) if crate::schemas::is_valid_id(id) => (
            "POST /api/v1/session/:id/savings",
            handlers::save_savings(state, ctx, id, body).await,
        ),
        ("POST", ["api", "v1", "session", id, "translate"]) if crate::schemas::is_valid_id(id) => (
            "POST /api/v1/session/:id/translate",
            handlers::translate_habit(state, ctx, id, body).await,
        ),
        ("PATCH", ["api", "v1", "session", id, "transactions", txn_id, "classification"])
            if crate::schemas::is_valid_id(id) && crate::schemas::is_valid_id(txn_id) =>
        {
            (
                "PATCH /api/v1/session/:id/transactions/:txn_id/classification",
                handlers::override_classification(state, ctx, id, txn_id, body).await,
            )
        }
        ("DELETE", ["api", "v1", "session", id]) if crate::schemas::is_valid_id(id) => (
            "DELETE /api/v1/session/:id",
            handlers::delete_session(state, ctx, id).await,
        ),
        ("POST", ["api", "v1", "call", "start"]) => (
            "POST /api/v1/call/start",
            handlers::call_start(state, ctx, body).await,
        ),
        ("POST", ["api", "v1", "call", "transcribe"]) => (
            "POST /api/v1/call/transcribe",
            handlers::call_transcribe(state, ctx, body).await,
        ),
        ("POST", ["api", "v1", "call", "turn"]) => (
            "POST /api/v1/call/turn",
            handlers::call_turn(state, ctx, body).await,
        ),
        ("GET", ["api", "v1", "autopsy", id]) if crate::schemas::is_valid_id(id) => (
            "GET /api/v1/autopsy/:id",
            handlers::get_autopsy(state, ctx, id).await,
        ),
        _ => {
            if path_matches_any_route(&segs) {
                (
                    "method_not_allowed",
                    Err(AppError::new(
                        405,
                        "METHOD_NOT_ALLOWED",
                        "Method not allowed for this route.",
                        false,
                    )),
                )
            } else {
                ("unmatched", Err(AppError::not_found("Route not found.")))
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Body helpers
// ---------------------------------------------------------------------------

/// Read a JSON body with an explicit byte limit. Exceeding it is 413.
pub async fn read_body_limited(body: Body, limit: usize) -> Result<Bytes, AppError> {
    to_bytes(body, limit)
        .await
        .map_err(|_| AppError::payload_too_large("Request body is too large."))
}

/// Parse a JSON body into a typed request. Empty bodies are 400 BAD_REQUEST;
/// parse errors use the endpoint-specific status/code.
pub fn parse_json<T: DeserializeOwned>(
    bytes: &Bytes,
    status: u16,
    code: &'static str,
    prefix: &str,
) -> Result<T, AppError> {
    if bytes.is_empty() {
        return Err(AppError::bad_request("Request body is required."));
    }
    serde_json::from_slice::<T>(bytes)
        .map_err(|e| AppError::new(status, code, format!("{prefix}: {e}"), false))
}

#[derive(Debug, Clone)]
pub struct FormField {
    pub name: String,
    pub file_name: Option<String>,
    pub content_type: Option<String>,
    pub bytes: Bytes,
}

/// Parse a multipart/form-data body with a hard total byte limit.
pub async fn parse_multipart(
    body: Body,
    content_type: Option<&str>,
    max_bytes: usize,
) -> Result<Vec<FormField>, AppError> {
    let ct = content_type.unwrap_or("");
    if !ct.to_ascii_lowercase().starts_with("multipart/form-data") {
        return Err(AppError::unsupported_media("Expected multipart/form-data."));
    }
    let boundary = multer::parse_boundary(ct)
        .map_err(|_| AppError::bad_request("Malformed multipart boundary."))?;
    let mut multipart = multer::Multipart::new(body.into_data_stream(), boundary);
    let mut fields: Vec<FormField> = Vec::new();
    let mut total: usize = 0;

    loop {
        let field = match multipart.next_field().await {
            Ok(Some(field)) => field,
            Ok(None) => break,
            Err(err) => {
                let text = err.to_string().to_ascii_lowercase();
                if text.contains("size") || text.contains("length") || text.contains("limit") {
                    return Err(AppError::payload_too_large("Request body is too large."));
                }
                return Err(AppError::bad_request("Malformed multipart body."));
            }
        };
        let name = field.name().unwrap_or("").to_string();
        let file_name = field.file_name().map(|s| s.to_string());
        let field_type = field.content_type().map(|s| s.to_string());
        let mut buf: Vec<u8> = Vec::new();
        let mut field = field;
        loop {
            match field.chunk().await {
                Ok(Some(chunk)) => {
                    total += chunk.len();
                    if total > max_bytes {
                        return Err(AppError::payload_too_large("Request body is too large."));
                    }
                    buf.extend_from_slice(&chunk);
                }
                Ok(None) => break,
                Err(err) => {
                    let text = err.to_string().to_ascii_lowercase();
                    if text.contains("size") || text.contains("length") || text.contains("limit") {
                        return Err(AppError::payload_too_large("Request body is too large."));
                    }
                    return Err(AppError::bad_request("Malformed multipart body."));
                }
            }
        }
        fields.push(FormField {
            name,
            file_name,
            content_type: field_type,
            bytes: Bytes::from(buf),
        });
    }
    Ok(fields)
}

pub fn field_str<'a>(fields: &'a [FormField], name: &str) -> Option<&'a str> {
    fields
        .iter()
        .find(|f| f.name == name)
        .and_then(|f| std::str::from_utf8(&f.bytes).ok())
}

pub fn field_file<'a>(fields: &'a [FormField], name: &str) -> Option<&'a FormField> {
    fields.iter().find(|f| f.name == name)
}
