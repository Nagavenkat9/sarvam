// Single AppError type mapped to the PRD error envelope:
// { error: { code, message, retryable }, request_id }

use serde_json::{json, Value};

#[derive(Debug, Clone)]
pub struct AppError {
    pub status: u16,
    pub code: &'static str,
    pub message: String,
    pub retryable: bool,
}

impl AppError {
    pub fn new(
        status: u16,
        code: &'static str,
        message: impl Into<String>,
        retryable: bool,
    ) -> Self {
        Self {
            status,
            code,
            message: message.into(),
            retryable,
        }
    }

    pub fn bad_request(message: impl Into<String>) -> Self {
        Self::new(400, "BAD_REQUEST", message, false)
    }

    pub fn unauthorized() -> Self {
        Self::new(
            401,
            "UNAUTHORIZED",
            "Missing or invalid session token.",
            false,
        )
    }

    pub fn not_found(message: impl Into<String>) -> Self {
        Self::new(404, "NOT_FOUND", message, false)
    }

    pub fn session_expired() -> Self {
        Self::new(
            410,
            "SESSION_EXPIRED",
            "This session has expired. Start a new one.",
            false,
        )
    }

    pub fn payload_too_large(message: impl Into<String>) -> Self {
        Self::new(413, "PAYLOAD_TOO_LARGE", message, false)
    }

    pub fn unsupported_media(message: impl Into<String>) -> Self {
        Self::new(415, "UNSUPPORTED_MEDIA", message, false)
    }

    pub fn internal() -> Self {
        Self::new(500, "INTERNAL", "Something went wrong on the server.", true)
    }
}

pub fn error_envelope(error: &AppError, request_id: &str) -> Value {
    json!({
        "error": {
            "code": error.code,
            "message": error.message,
            "retryable": error.retryable,
        },
        "request_id": request_id,
    })
}
