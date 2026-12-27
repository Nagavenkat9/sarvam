// Bounded in-memory session store (DashMap). No persistence, no accounts.
// - Session IDs are opaque; the bearer token is the authorization secret.
// - Only a SHA-256 hash of the token is stored; the raw token is returned once.
// - Idle expiry (default 60 min) and absolute expiry (default 2 h).
// - Expired sessions keep a short-lived tombstone so clients get 410.
// - Each session is guarded by a tokio Mutex so updates are serialized.
// - Provider artifacts (cloned voices) are deleted on expiry/delete when the
//   provider is configured; Document AI uploads cannot be deleted via the
//   documented API and are reported as "pending" cleanup.

use std::collections::HashMap;
use std::sync::Arc;
use std::time::{Duration, Instant};

use dashmap::DashMap;
use sha2::{Digest, Sha256};
use tokio::sync::{Mutex, OwnedMutexGuard};
use uuid::Uuid;

use crate::config::AppConfig;
use crate::error::AppError;
use crate::provider::ProviderClient;
use crate::types::{
    Assessment, AudioPayload, Classification, EndedReason, Language, Persona, SavingsResult,
    SessionStatus, StatementPeriod, Tone, TransactionItem, TurnAction, TurnResponse,
};

#[derive(Debug, Clone)]
pub struct TurnRecord {
    pub turn_id: String,
    pub round: u8,
    pub txn_id: String,
    pub action: TurnAction,
    pub text_excuse: String,
    pub classification: Option<Classification>,
    pub assessment: Assessment,
    pub reply_text: String,
    pub created_at: Instant,
}

#[derive(Debug, Clone)]
pub struct IdempotencyRecord {
    pub kind: &'static str,
    pub fingerprint: String,
    pub response: serde_json::Value,
}

#[derive(Debug)]
pub struct Session {
    pub id: String,
    pub token_hash: [u8; 32],
    pub created_at: Instant,
    pub last_activity_at: Instant,
    pub expires_at: Instant,
    pub status: SessionStatus,
    pub ended_reason: Option<EndedReason>,
    pub sample_id: Option<String>,
    pub statement_period: Option<StatementPeriod>,
    pub transactions: Vec<TransactionItem>,
    pub target_txn_ids: Vec<String>,
    pub language: Option<Language>,
    pub tone: Option<Tone>,
    pub voice_mode: &'static str,
    pub persona: Persona,
    pub clone_available: bool,
    /// Server-side only. Never returned to clients or logged.
    pub voice_id: Option<String>,
    /// True when a document was sent to Sarvam Document AI (upstream artifact).
    pub used_document_ai: bool,
    pub hangup_enabled: bool,
    pub current_round: u8,
    pub active_txn_id: Option<String>,
    pub turn_id: Option<String>,
    pub turns: Vec<TurnRecord>,
    pub strikes_total: u32,
    pub last_result: Option<TurnResponse>,
    pub idempotency: HashMap<String, IdempotencyRecord>,
    pub in_flight: bool,
    pub savings: Option<SavingsResult>,
    pub export_audio: Option<AudioPayload>,
}

impl Session {
    fn wipe(&mut self) {
        self.token_hash = [0u8; 32];
        self.transactions.clear();
        self.target_txn_ids.clear();
        self.turns.clear();
        self.idempotency.clear();
        self.savings = None;
        self.export_audio = None;
        self.voice_id = None;
        self.active_txn_id = None;
        self.turn_id = None;
        self.last_result = None;
        self.statement_period = None;
        self.language = None;
        self.tone = None;
    }
}

pub fn hash_token(token: &str) -> [u8; 32] {
    let digest = Sha256::digest(token.as_bytes());
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    out
}

fn constant_time_eq(a: &[u8; 32], b: &[u8; 32]) -> bool {
    let mut diff: u8 = 0;
    for i in 0..32 {
        diff |= a[i] ^ b[i];
    }
    diff == 0
}

pub fn new_session_id() -> String {
    let raw = Uuid::new_v4().simple().to_string();
    format!("sess_{}", &raw[..18])
}

pub fn new_turn_id() -> String {
    let raw = Uuid::new_v4().simple().to_string();
    format!("turn_{}", &raw[..18])
}

/// 256 bits of entropy from two independent UUID v4 values (64 hex chars).
fn new_token() -> String {
    format!("{}{}", Uuid::new_v4().simple(), Uuid::new_v4().simple())
}

fn parse_bearer(header: Option<&str>) -> Option<&str> {
    let raw = header?.trim();
    let token = raw.strip_prefix("Bearer ")?;
    if !(20..=200).contains(&token.len()) {
        return None;
    }
    if !token
        .bytes()
        .all(|c| c.is_ascii_alphanumeric() || c == b'_' || c == b'-')
    {
        return None;
    }
    Some(token)
}

pub struct SessionStore {
    config: AppConfig,
    provider: ProviderClient,
    sessions: DashMap<String, Arc<Mutex<Session>>>,
    tombstones: DashMap<String, Instant>,
    rate_buckets: DashMap<String, Vec<Instant>>,
}

impl SessionStore {
    pub fn new(config: AppConfig) -> Self {
        let provider = ProviderClient::new(&config);
        Self {
            config,
            provider,
            sessions: DashMap::new(),
            tombstones: DashMap::new(),
            rate_buckets: DashMap::new(),
        }
    }

    pub fn provider(&self) -> &ProviderClient {
        &self.provider
    }

    /// Throws 429 if this IP has created too many sessions in the window.
    pub fn check_rate_limit(&self, ip: &str) -> Result<(), AppError> {
        let now = Instant::now();
        let cutoff = now.checked_sub(self.config.rate_limit_window);
        let count = self
            .rate_buckets
            .get(ip)
            .map(|bucket| match cutoff {
                Some(c) => bucket.iter().filter(|t| **t > c).count(),
                None => bucket.len(),
            })
            .unwrap_or(0);
        if count >= self.config.rate_limit_max_sessions {
            return Err(AppError::new(
                429,
                "RATE_LIMITED",
                "Too many new sessions from this address. Please try again later.",
                true,
            ));
        }
        Ok(())
    }

    pub fn record_session_creation(&self, ip: &str) {
        let now = Instant::now();
        let cutoff = now.checked_sub(self.config.rate_limit_window);
        let mut bucket = self.rate_buckets.entry(ip.to_string()).or_default();
        if let Some(c) = cutoff {
            bucket.retain(|t| *t > c);
        }
        bucket.push(now);
    }

    /// Reject excess load before any paid provider call.
    pub fn check_capacity(&self) -> Result<(), AppError> {
        if self.sessions.len() >= self.config.max_sessions {
            return Err(AppError::new(
                429,
                "CAPACITY_EXCEEDED",
                "The demo is at capacity right now. Please try again in a few minutes.",
                true,
            ));
        }
        Ok(())
    }

    pub async fn create(
        &self,
        sample_id: Option<String>,
        transactions: Vec<TransactionItem>,
        statement_period: Option<StatementPeriod>,
        used_document_ai: bool,
    ) -> Result<(Arc<Mutex<Session>>, String), AppError> {
        self.cleanup().await;
        self.check_capacity()?;
        let now = Instant::now();
        let token = new_token();
        let session = Session {
            id: new_session_id(),
            token_hash: hash_token(&token),
            created_at: now,
            last_activity_at: now,
            expires_at: now + self.config.session_absolute,
            status: SessionStatus::Review,
            ended_reason: None,
            sample_id,
            statement_period,
            transactions,
            target_txn_ids: Vec::new(),
            language: None,
            tone: None,
            voice_mode: "preset",
            persona: Persona::FutureYou,
            clone_available: self.provider.clone_enabled(),
            voice_id: None,
            used_document_ai,
            hangup_enabled: false,
            current_round: 0,
            active_txn_id: None,
            turn_id: None,
            turns: Vec::new(),
            strikes_total: 0,
            last_result: None,
            idempotency: HashMap::new(),
            in_flight: false,
            savings: None,
            export_audio: None,
        };
        let id = session.id.clone();
        let cell = Arc::new(Mutex::new(session));
        self.sessions.insert(id, cell.clone());
        Ok((cell, token))
    }

    /// Resolve a session and verify its bearer token. Order of checks:
    /// tombstone (410) -> unknown (404) -> expired (410) -> bad token (401).
    /// Successful access refreshes the idle timer.
    pub async fn authorize(
        &self,
        session_id: &str,
        auth_header: Option<&str>,
    ) -> Result<OwnedMutexGuard<Session>, AppError> {
        let now = Instant::now();
        if let Some(tombstone_at) = self.tombstones.get(session_id).map(|r| *r) {
            if now.duration_since(tombstone_at) > self.config.tombstone_ttl {
                self.tombstones.remove(session_id);
            } else {
                return Err(AppError::session_expired());
            }
        }
        let cell = self
            .sessions
            .get(session_id)
            .map(|r| r.value().clone())
            .ok_or_else(|| AppError::not_found("Session not found."))?;

        let mut guard = cell.lock_owned().await;
        // The session may have been expired while we waited for the lock.
        if !self.sessions.contains_key(session_id) {
            drop(guard);
            if self.tombstones.contains_key(session_id) {
                return Err(AppError::session_expired());
            }
            return Err(AppError::not_found("Session not found."));
        }
        if now >= guard.expires_at
            || now.duration_since(guard.last_activity_at) >= self.config.session_idle
        {
            drop(guard);
            self.expire_if_expired(session_id).await;
            return Err(AppError::session_expired());
        }
        let token = parse_bearer(auth_header).ok_or_else(AppError::unauthorized)?;
        let candidate = hash_token(token);
        if !constant_time_eq(&candidate, &guard.token_hash) {
            return Err(AppError::unauthorized());
        }
        guard.last_activity_at = now;
        Ok(guard)
    }

    async fn delete_provider_voice(&self, voice_id: &str) -> bool {
        if !self.provider.clone_enabled() {
            return false;
        }
        self.provider.delete_cloned_voice(voice_id).await.is_ok()
    }

    /// Expire a session only if it is still expired under the lock.
    async fn expire_if_expired(&self, session_id: &str) -> bool {
        let Some(cell) = self.sessions.get(session_id).map(|r| r.value().clone()) else {
            return false;
        };
        let mut guard = cell.lock_owned().await;
        let now = Instant::now();
        let expired = now >= guard.expires_at
            || now.duration_since(guard.last_activity_at) >= self.config.session_idle;
        if !expired {
            return false;
        }
        let voice_id = guard.voice_id.take();
        guard.wipe();
        drop(guard);
        self.sessions.remove(session_id);
        self.tombstones
            .insert(session_id.to_string(), Instant::now());
        if let Some(vid) = voice_id {
            let _ = self.delete_provider_voice(&vid).await;
        }
        true
    }

    /// Explicit user deletion: data is discarded and the ID becomes unknown (404).
    /// Returns the honest provider cleanup status.
    pub async fn delete(&self, session_id: &str) -> &'static str {
        let Some((_, cell)) = self.sessions.remove(session_id) else {
            return "not_applicable";
        };
        let mut guard = cell.lock().await;
        let voice_id = guard.voice_id.take();
        let used_document_ai = guard.used_document_ai;
        guard.wipe();
        drop(guard);
        if let Some(vid) = voice_id {
            if self.delete_provider_voice(&vid).await {
                return "deleted";
            }
            return "failed";
        }
        if used_document_ai {
            // Document AI jobs have no documented delete endpoint; upstream
            // retention is unverified, so report honestly.
            return "pending";
        }
        "not_applicable"
    }

    /// Remove expired sessions, old tombstones and stale rate-limit buckets.
    pub async fn cleanup(&self) {
        let now = Instant::now();
        let ids: Vec<String> = self.sessions.iter().map(|r| r.key().clone()).collect();
        for id in ids {
            let Some(cell) = self.sessions.get(&id).map(|r| r.value().clone()) else {
                continue;
            };
            let expired = match cell.try_lock() {
                Ok(guard) => {
                    now >= guard.expires_at
                        || now.duration_since(guard.last_activity_at) >= self.config.session_idle
                }
                Err(_) => false, // in-flight request; try again next sweep
            };
            if expired {
                self.expire_if_expired(&id).await;
            }
        }
        let stale_tombstones: Vec<String> = self
            .tombstones
            .iter()
            .filter(|r| now.duration_since(*r.value()) > self.config.tombstone_ttl)
            .map(|r| r.key().clone())
            .collect();
        for id in stale_tombstones {
            self.tombstones.remove(&id);
        }
        let cutoff = now.checked_sub(self.config.rate_limit_window);
        if let Some(c) = cutoff {
            self.rate_buckets.retain(|_, bucket| {
                bucket.retain(|t| *t > c);
                !bucket.is_empty()
            });
        }
    }

    /// Spawn the periodic cleanup task. Returns a handle that aborts on drop.
    pub fn spawn_cleanup(self: &Arc<Self>) -> tokio::task::JoinHandle<()> {
        let store = Arc::clone(self);
        let interval = store.config.cleanup_interval.max(Duration::from_millis(5));
        tokio::spawn(async move {
            let mut ticker = tokio::time::interval(interval);
            ticker.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
            loop {
                ticker.tick().await;
                store.cleanup().await;
            }
        })
    }

    /// Test/diagnostic counters only; never exposes session contents.
    pub fn stats(&self) -> (usize, usize) {
        (self.sessions.len(), self.tombstones.len())
    }
}
