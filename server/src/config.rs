// Runtime configuration. All limits are configurable so tests can exercise
// expiry, rate limiting and capacity without waiting for production windows.

use std::time::Duration;

#[derive(Debug, Clone)]
pub struct AppConfig {
    pub port: u16,
    pub host: String,
    pub cors_origins: Vec<String>,
    pub session_idle: Duration,
    pub session_absolute: Duration,
    pub max_sessions: usize,
    pub rate_limit_window: Duration,
    pub rate_limit_max_sessions: usize,
    pub max_json_bytes: usize,
    pub max_upload_bytes: usize,
    pub max_audio_bytes: usize,
    pub max_transactions: usize,
    pub cleanup_interval: Duration,
    pub tombstone_ttl: Duration,
    pub log_requests: bool,
    pub trust_proxy: bool,

    // --- Sarvam provider configuration (see docs/provider-capabilities.md) ---
    /// Read from SARVAM_API_KEY. Never logged. When absent the server runs in
    /// "local-deterministic" mode and makes no provider calls.
    pub sarvam_api_key: Option<String>,
    /// Override for tests / self-hosted gateways. Default https://api.sarvam.ai
    pub sarvam_api_base: String,
    pub provider_timeout: Duration,
    pub provider_max_retries: u32,
    pub provider_poll_interval: Duration,
    pub provider_poll_timeout: Duration,
    /// Instant Voice Cloning stays disabled unless the operator explicitly
    /// enables it after verifying consent, entitlement and provider deletion.
    pub enable_voice_clone: bool,
    /// Tamil is conditional on successful end-to-end provider tests.
    pub enable_tamil: bool,
}

impl AppConfig {
    pub fn from_env() -> Self {
        let mut config = Self::default();
        if let Ok(v) = std::env::var("PORT") {
            if let Ok(p) = v.trim().parse::<u16>() {
                config.port = p;
            }
        }
        if let Ok(v) = std::env::var("HOST") {
            if !v.trim().is_empty() {
                config.host = v.trim().to_string();
            }
        }
        if let Ok(v) = std::env::var("CORS_ORIGINS") {
            let origins: Vec<String> = v
                .split(',')
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty())
                .collect();
            if !origins.is_empty() {
                config.cors_origins = origins;
            }
        }
        config.session_idle = duration_env("SESSION_IDLE_MS", config.session_idle);
        config.session_absolute = duration_env("SESSION_ABSOLUTE_MS", config.session_absolute);
        config.max_sessions = usize_env("MAX_SESSIONS", config.max_sessions);
        config.rate_limit_window = duration_env("RATE_LIMIT_WINDOW_MS", config.rate_limit_window);
        config.rate_limit_max_sessions =
            usize_env("RATE_LIMIT_MAX_SESSIONS", config.rate_limit_max_sessions);
        config.max_json_bytes = usize_env("MAX_JSON_BYTES", config.max_json_bytes);
        config.max_upload_bytes = usize_env("MAX_UPLOAD_BYTES", config.max_upload_bytes);
        config.max_audio_bytes = usize_env("MAX_AUDIO_BYTES", config.max_audio_bytes);
        config.max_transactions = usize_env("MAX_TRANSACTIONS", config.max_transactions);
        config.cleanup_interval = duration_env("CLEANUP_INTERVAL_MS", config.cleanup_interval);
        config.tombstone_ttl = duration_env("TOMBSTONE_TTL_MS", config.tombstone_ttl);
        config.log_requests = bool_env("LOG_REQUESTS", config.log_requests);
        config.trust_proxy = bool_env("TRUST_PROXY", config.trust_proxy);

        config.sarvam_api_key = std::env::var("SARVAM_API_KEY")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty());
        if let Ok(v) = std::env::var("SARVAM_API_BASE_URL") {
            let trimmed = v.trim().trim_end_matches('/').to_string();
            if !trimmed.is_empty() {
                config.sarvam_api_base = trimmed;
            }
        }
        config.provider_timeout = duration_env("PROVIDER_TIMEOUT_MS", config.provider_timeout);
        config.provider_max_retries = u32_env("PROVIDER_MAX_RETRIES", config.provider_max_retries);
        config.provider_poll_interval =
            duration_env("PROVIDER_POLL_INTERVAL_MS", config.provider_poll_interval);
        config.provider_poll_timeout =
            duration_env("PROVIDER_POLL_TIMEOUT_MS", config.provider_poll_timeout);
        config.enable_voice_clone = bool_env("ENABLE_VOICE_CLONE", config.enable_voice_clone);
        config.enable_tamil = bool_env("ENABLE_TAMIL", config.enable_tamil);
        config
    }

    /// Deterministic defaults for integration tests: no logging, high limits,
    /// no provider key (local deterministic mode).
    pub fn for_tests() -> Self {
        Self {
            port: 0,
            host: "127.0.0.1".to_string(),
            log_requests: false,
            rate_limit_max_sessions: 100_000,
            max_sessions: 100_000,
            cleanup_interval: Duration::from_secs(60),
            provider_poll_interval: Duration::from_millis(10),
            provider_poll_timeout: Duration::from_secs(5),
            provider_timeout: Duration::from_secs(5),
            ..Self::default()
        }
    }

    /// True when a provider key is configured.
    pub fn provider_live(&self) -> bool {
        self.sarvam_api_key.is_some()
    }
}

impl Default for AppConfig {
    fn default() -> Self {
        Self {
            port: 8080,
            host: "0.0.0.0".to_string(),
            cors_origins: vec![
                "http://localhost:5173".to_string(),
                "http://127.0.0.1:5173".to_string(),
            ],
            session_idle: Duration::from_secs(60 * 60),
            session_absolute: Duration::from_secs(2 * 60 * 60),
            max_sessions: 100,
            rate_limit_window: Duration::from_secs(10 * 60),
            rate_limit_max_sessions: 3,
            max_json_bytes: 256 * 1024,
            max_upload_bytes: 5 * 1024 * 1024,
            max_audio_bytes: 3 * 1024 * 1024,
            max_transactions: 200,
            cleanup_interval: Duration::from_secs(30),
            tombstone_ttl: Duration::from_secs(10 * 60),
            log_requests: true,
            trust_proxy: false,
            sarvam_api_key: None,
            sarvam_api_base: "https://api.sarvam.ai".to_string(),
            provider_timeout: Duration::from_secs(12),
            provider_max_retries: 1,
            provider_poll_interval: Duration::from_millis(1500),
            provider_poll_timeout: Duration::from_secs(30),
            enable_voice_clone: false,
            enable_tamil: false,
        }
    }
}

fn duration_env(key: &str, fallback: Duration) -> Duration {
    match std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
    {
        Some(ms) => Duration::from_millis(ms),
        None => fallback,
    }
}

fn usize_env(key: &str, fallback: usize) -> usize {
    match std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<usize>().ok())
    {
        Some(n) => n,
        None => fallback,
    }
}

fn u32_env(key: &str, fallback: u32) -> u32 {
    match std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<u32>().ok())
    {
        Some(n) => n,
        None => fallback,
    }
}

fn bool_env(key: &str, fallback: bool) -> bool {
    match std::env::var(key) {
        Ok(v) => v == "1" || v.eq_ignore_ascii_case("true"),
        Err(_) => fallback,
    }
}
