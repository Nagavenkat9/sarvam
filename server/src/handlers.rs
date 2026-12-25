// Route handlers. All handlers return Result<Value, AppError>; app.rs wraps
// them in the JSON response / error envelope with a request_id.

use std::collections::{HashMap, HashSet};
use std::sync::Arc;
use std::time::Instant;

use axum::body::Body;
use serde_json::{json, Value};

use crate::app::{
    field_file, field_str, parse_json, parse_multipart, read_body_limited, AppState, Ctx,
    API_VERSION, IMPLEMENTED_FEATURES,
};
use crate::autopsy::{compute_autopsy, AutopsySource};
use crate::error::AppError;
use crate::extract::{map_extraction_result, ExtractionOutcome};
use crate::money::{MAX_AMOUNT_PAISE, MAX_BASELINE_PAISE};
use crate::provider::{ProviderClient, ProviderError};
use crate::rubric::classify_excuse;
use crate::savings::{compute_savings, SavingsInput};
use crate::schemas::{
    is_valid_date_string, is_valid_timestamp, local_date_of_timestamp, CallStartRequest,
    CallTurnRequest, OverrideClassificationRequest, ParseSampleRequest, ReviewRequest,
    ReviewTransaction, SavingsRequest, TranslateRequest, VoicePresetRequest,
};
use crate::store::{new_turn_id, IdempotencyRecord, Session, TurnRecord};
use crate::templates::{
    build_assessment_reason, build_export_roast, build_feedback, build_question, get_pack,
    QuestionTxn,
};
use crate::types::{
    Assessment, AssessmentSource, AudioPayload, CallReply, Classification, Direction, EndedReason,
    Language, Origin, Persona, SampleSummary, SessionStatus, Tone, TransactionItem, TurnAction,
    TurnResponse,
};

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------

fn invalid_review(message: impl Into<String>) -> AppError {
    AppError::new(422, "INVALID_REVIEW", message, false)
}

fn invalid_turn(message: impl Into<String>) -> AppError {
    AppError::new(422, "INVALID_TURN", message, false)
}

fn invalid_savings(message: impl Into<String>) -> AppError {
    AppError::new(422, "INVALID_SAVINGS", message, false)
}

fn to_value<T: serde::Serialize>(value: &T) -> Result<Value, AppError> {
    serde_json::to_value(value).map_err(|_| AppError::internal())
}

fn detect_upload_kind(bytes: &[u8], mime_raw: &str) -> Option<&'static str> {
    let mime = mime_raw
        .split(';')
        .next()
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    let magic = if bytes.starts_with(b"%PDF-") {
        "pdf"
    } else if bytes.starts_with(&[0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) {
        "png"
    } else if bytes.starts_with(&[0xff, 0xd8, 0xff]) {
        "jpg"
    } else {
        return None;
    };
    match mime.as_str() {
        "" | "application/octet-stream" => Some(magic),
        "application/pdf" if magic == "pdf" => Some(magic),
        "image/png" if magic == "png" => Some(magic),
        "image/jpeg" | "image/jpg" if magic == "jpg" => Some(magic),
        _ => None,
    }
}

fn is_audio_mime(mime_raw: &str) -> bool {
    let mime = mime_raw
        .split(';')
        .next()
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    mime == "video/webm" || mime.starts_with("audio/")
}

/// Map a provider failure to the PRD error envelope. `bad_request` is used for
/// 4xx provider rejections (e.g. unreadable statement / rejected clone clip).
fn map_provider_error(
    err: ProviderError,
    bad_request: AppError,
    unavailable_message: &str,
) -> AppError {
    match err {
        ProviderError::BadRequest(_) => bad_request,
        ProviderError::Auth(_) => AppError::new(
            503,
            "PROVIDER_UNAVAILABLE",
            format!("{unavailable_message} (provider authentication failed)"),
            false,
        ),
        ProviderError::Quota(_) => AppError::new(
            503,
            "PROVIDER_UNAVAILABLE",
            format!("{unavailable_message} (provider credits exhausted)"),
            false,
        ),
        ProviderError::RateLimited(_) => AppError::new(
            429,
            "RATE_LIMITED",
            "The provider is rate limiting requests. Please try again shortly.",
            true,
        ),
        ProviderError::Timeout => AppError::new(
            504,
            "PROVIDER_TIMEOUT",
            format!("{unavailable_message} (timed out)"),
            true,
        ),
        ProviderError::Unavailable(_) => AppError::new(
            503,
            "PROVIDER_UNAVAILABLE",
            unavailable_message.to_string(),
            true,
        ),
        ProviderError::BadResponse(_) => AppError::new(
            502,
            "PROVIDER_BAD_RESPONSE",
            format!("{unavailable_message} (unexpected provider response)"),
            true,
        ),
    }
}

/// Synthesize speech when a provider is configured. Failures are non-fatal:
/// the caller falls back to captions (audio = null).
async fn synthesize_for_session(
    provider: &ProviderClient,
    session: &Session,
    text: &str,
    tone: Tone,
    persona: Persona,
    allow_clone: bool,
) -> Option<AudioPayload> {
    if !provider.is_live() {
        return None;
    }
    let lang = session.language.unwrap_or(Language::English);
    if allow_clone && session.voice_mode == "clone" {
        if let Some(voice_id) = session.voice_id.as_deref() {
            if let Ok(audio) = provider.synthesize_cloned(voice_id, text, lang).await {
                return Some(audio);
            }
        }
    }
    provider.synthesize(text, lang, persona, tone).await.ok()
}

async fn make_reply(
    provider: &ProviderClient,
    session: &Session,
    round: u8,
    turn_id: String,
    txn: &TransactionItem,
    tone: Tone,
) -> CallReply {
    let lang = session.language.unwrap_or(Language::English);
    let text = build_question(
        lang,
        tone,
        &QuestionTxn {
            amount_paise: txn.amount_paise,
            merchant: &txn.merchant,
            date_local: txn.date_local.as_deref(),
        },
    );
    let audio = synthesize_for_session(provider, session, &text, tone, session.persona, true).await;
    CallReply {
        round,
        turn_id,
        active_txn_id: txn.id.clone(),
        roast_text: text,
        audio,
    }
}

/// F05 Excuse-O-Meter: Prism when configured and reachable, otherwise the
/// transparent local rubric. Never affects financial totals.
async fn assess_excuse(
    provider: &ProviderClient,
    lang: Language,
    txn: &TransactionItem,
    excuse: &str,
) -> Assessment {
    if provider.is_live() {
        if let Ok(score) = provider
            .score_excuse(
                &txn.merchant,
                txn.amount_paise,
                txn.date_local.as_deref(),
                excuse,
            )
            .await
        {
            let label = if score.confidence < 0.35 {
                Classification::Uncertain
            } else {
                score.label
            };
            let reason = build_assessment_reason(
                lang,
                AssessmentSource::Prism,
                label,
                Some(score.confidence),
            );
            return Assessment {
                label,
                reason,
                source: AssessmentSource::Prism,
                confidence: Some(score.confidence),
            };
        }
    }
    let rubric = classify_excuse(excuse);
    if rubric.ambiguous {
        Assessment {
            label: Classification::Uncertain,
            reason: build_assessment_reason(
                lang,
                AssessmentSource::Unknown,
                Classification::Uncertain,
                None,
            ),
            source: AssessmentSource::Unknown,
            confidence: None,
        }
    } else {
        Assessment {
            label: rubric.label,
            reason: build_assessment_reason(lang, AssessmentSource::Rubric, rubric.label, None),
            source: AssessmentSource::Rubric,
            confidence: None,
        }
    }
}

// ---------------------------------------------------------------------------
// Health & samples
// ---------------------------------------------------------------------------

pub fn health(state: &Arc<AppState>) -> Result<Value, AppError> {
    let provider = state.store.provider();
    let mut languages: Vec<&str> = Language::RELEASE.iter().map(|l| l.as_str()).collect();
    if state.config.enable_tamil {
        languages.push("tamil");
    }
    Ok(json!({
        "status": "ok",
        "version": API_VERSION,
        "features": IMPLEMENTED_FEATURES,
        "mode": if provider.is_live() { "sarvam" } else { "local-deterministic" },
        "providers": provider.status(),
        "languages": languages,
    }))
}

pub fn samples(state: &Arc<AppState>) -> Result<Value, AppError> {
    let list: Vec<SampleSummary> = state
        .samples
        .iter()
        .map(|s| SampleSummary {
            id: s.id.clone(),
            label: s.label.clone(),
            description: s.description.clone(),
        })
        .collect();
    Ok(json!({ "samples": list }))
}

// ---------------------------------------------------------------------------
// POST /api/v1/parse-statement  (F01 samples, F02 upload)
// ---------------------------------------------------------------------------

pub async fn parse_statement(
    state: &Arc<AppState>,
    ctx: &Ctx,
    body: Body,
) -> Result<Value, AppError> {
    let content_type = ctx.header("content-type").unwrap_or("");
    let ct_lower = content_type.to_ascii_lowercase();

    if ct_lower.starts_with("multipart/form-data") {
        let fields = parse_multipart(
            body,
            Some(content_type),
            state.config.max_upload_bytes + 64 * 1024,
        )
        .await?;
        let file = field_file(&fields, "file")
            .ok_or_else(|| AppError::bad_request("Multipart field 'file' is required."))?;
        if file.bytes.len() > state.config.max_upload_bytes {
            return Err(AppError::payload_too_large("File exceeds the 5 MB limit."));
        }
        if file.bytes.is_empty() {
            return Err(AppError::new(
                422,
                "UNREADABLE_STATEMENT",
                "The uploaded file is empty.",
                false,
            ));
        }
        let kind = detect_upload_kind(&file.bytes, file.content_type.as_deref().unwrap_or(""));
        if kind.is_none() {
            return Err(AppError::unsupported_media(
                "Only PDF, PNG or JPG files are supported.",
            ));
        }

        let provider = state.store.provider().clone();
        if !provider.is_live() {
            // No verified provider key configured: never fabricate extracted rows.
            return Err(AppError::new(
                503,
                "PROVIDER_UNAVAILABLE",
                "Document extraction is not available in this local build. Use a synthetic sample to continue.",
                true,
            ));
        }

        // Reject excess load before any paid provider call.
        state.store.check_rate_limit(&ctx.ip)?;
        state.store.check_capacity()?;

        let filename = file
            .file_name
            .clone()
            .unwrap_or_else(|| "statement".to_string());
        let mime = file
            .content_type
            .clone()
            .unwrap_or_else(|| "application/octet-stream".to_string());
        let result = provider
            .extract_document(&file.bytes, &filename, &mime)
            .await
            .map_err(|err| {
                map_provider_error(
                    err,
                    AppError::new(
                        422,
                        "UNREADABLE_STATEMENT",
                        "We couldn't read that statement. Try a clearer file or use a synthetic sample.",
                        false,
                    ),
                    "Document extraction is temporarily unavailable. Use a synthetic sample or try again shortly.",
                )
            })?;
        let ExtractionOutcome {
            transactions,
            statement_period,
            skipped_rows,
        } = map_extraction_result(&result)
            .map_err(|msg| AppError::new(422, "UNREADABLE_STATEMENT", msg, false))?;

        let (cell, token) = state
            .store
            .create(None, transactions, statement_period, true)
            .await?;
        state.store.record_session_creation(&ctx.ip);

        let session = cell.lock().await;
        let mut warnings: Vec<String> = Vec::new();
        if skipped_rows > 0 {
            warnings.push(format!(
                "{skipped_rows} row(s) were skipped because the amount could not be read."
            ));
        }
        warnings.push(
            "Extracted rows are candidates, not verified truth — review every row before the call."
                .to_string(),
        );
        return Ok(json!({
            "session_id": session.id,
            "session_token": token,
            "transactions": &session.transactions,
            "statement_period": &session.statement_period,
            "status": "review",
            "extraction_source": "sarvam-vision",
            "warnings": warnings,
        }));
    }

    if !ct_lower.starts_with("application/json") {
        return Err(AppError::unsupported_media(
            "Send application/json { sample_id } or multipart/form-data with a file.",
        ));
    }

    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: ParseSampleRequest = parse_json(
        &bytes,
        400,
        "BAD_REQUEST",
        "Request body must be { sample_id }",
    )?;
    let sample = state
        .samples
        .iter()
        .find(|s| s.id == req.sample_id)
        .ok_or_else(|| {
            AppError::new(
                422,
                "UNKNOWN_SAMPLE",
                "Unknown sample_id. Use GET /api/v1/samples to list synthetic samples.",
                false,
            )
        })?;
    if sample.transactions.len() > state.config.max_transactions {
        return Err(AppError::new(
            422,
            "UNREADABLE_STATEMENT",
            "Statement has too many transactions.",
            false,
        ));
    }

    state.store.check_rate_limit(&ctx.ip)?;
    let (cell, token) = state
        .store
        .create(
            Some(sample.id.clone()),
            sample.transactions.clone(),
            Some(sample.statement_period.clone()),
            false,
        )
        .await?;
    state.store.record_session_creation(&ctx.ip);

    let session = cell.lock().await;
    Ok(json!({
        "session_id": session.id,
        "session_token": token,
        "transactions": &session.transactions,
        "statement_period": &session.statement_period,
        "status": "review",
        "extraction_source": "sample",
        "warnings": [],
    }))
}

// ---------------------------------------------------------------------------
// PATCH /api/v1/session/:id/review  (F13)
// ---------------------------------------------------------------------------

pub async fn review_session(
    state: &Arc<AppState>,
    ctx: &Ctx,
    id: &str,
    body: Body,
) -> Result<Value, AppError> {
    let mut session = state.store.authorize(id, ctx.auth_header()).await?;
    if session.status != SessionStatus::Review && session.status != SessionStatus::Ready {
        return Err(AppError::new(
            409,
            "INVALID_STATE",
            "Transactions can only be reviewed before the call starts.",
            false,
        ));
    }

    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: ReviewRequest = parse_json(&bytes, 422, "INVALID_REVIEW", "Invalid review")?;

    // Every existing row must be reviewed exactly once; no unknown rows.
    if req.transactions.len() != session.transactions.len() {
        return Err(invalid_review(
            "Review must include every transaction in the session exactly once.",
        ));
    }

    let existing_ids: HashSet<&str> = session.transactions.iter().map(|t| t.id.as_str()).collect();
    let mut reviewed: HashMap<String, ReviewTransaction> = HashMap::new();
    for mut row in req.transactions {
        if !existing_ids.contains(row.id.as_str()) {
            return Err(invalid_review(format!(
                "Unknown transaction id: {}",
                row.id
            )));
        }
        if reviewed.contains_key(&row.id) {
            return Err(invalid_review(format!(
                "Duplicate transaction id: {}",
                row.id
            )));
        }
        if !(0..=MAX_AMOUNT_PAISE).contains(&row.amount_paise) {
            return Err(invalid_review(format!(
                "amount_paise out of range for {}",
                row.id
            )));
        }
        let merchant = row.merchant.trim().to_string();
        if merchant.is_empty() || merchant.chars().count() > 80 {
            return Err(invalid_review(format!(
                "merchant must be 1-80 characters for {}",
                row.id
            )));
        }
        row.merchant = merchant;

        match (&row.timestamp, &row.date_local) {
            (Some(ts), Some(d)) => {
                if !is_valid_timestamp(ts) {
                    return Err(invalid_review(format!("Invalid timestamp for {}", row.id)));
                }
                if d != local_date_of_timestamp(ts) {
                    return Err(invalid_review(format!(
                        "date_local does not match timestamp for {}",
                        row.id
                    )));
                }
            }
            (Some(ts), None) => {
                if !is_valid_timestamp(ts) {
                    return Err(invalid_review(format!("Invalid timestamp for {}", row.id)));
                }
                row.date_local = Some(local_date_of_timestamp(ts).to_string());
            }
            (None, Some(d)) => {
                if !is_valid_date_string(d) {
                    return Err(invalid_review(format!("Invalid date_local for {}", row.id)));
                }
            }
            (None, None) => {}
        }
        reviewed.insert(row.id.clone(), row);
    }

    if let Some(period) = &req.statement_period {
        if let Some(start) = &period.start {
            if !is_valid_date_string(start) {
                return Err(invalid_review("statement_period.start must be YYYY-MM-DD."));
            }
        }
        if let Some(end) = &period.end {
            if !is_valid_date_string(end) {
                return Err(invalid_review("statement_period.end must be YYYY-MM-DD."));
            }
        }
        if let (Some(start), Some(end)) = (&period.start, &period.end) {
            if start > end {
                return Err(invalid_review(
                    "statement_period.start must not be after statement_period.end.",
                ));
            }
        }
    }

    if req.target_txn_ids.len() > 3 {
        return Err(invalid_review(
            "Select at most three transactions to discuss.",
        ));
    }
    let mut seen_targets: HashSet<&str> = HashSet::new();
    for target_id in &req.target_txn_ids {
        if !seen_targets.insert(target_id.as_str()) {
            return Err(invalid_review("target_txn_ids must be unique."));
        }
        let row = reviewed
            .get(target_id)
            .ok_or_else(|| invalid_review(format!("Unknown target transaction id: {target_id}")))?;
        if row.excluded {
            return Err(invalid_review(
                "Excluded transactions cannot be selected for discussion.",
            ));
        }
        if row.direction != Direction::Debit {
            return Err(invalid_review(
                "Only debit transactions can be selected for discussion.",
            ));
        }
    }

    for orig in session.transactions.iter_mut() {
        let row = reviewed.get(&orig.id).ok_or_else(AppError::internal)?;
        let changed = row.amount_paise != orig.amount_paise
            || row.merchant != orig.merchant
            || row.timestamp != orig.timestamp
            || row.date_local != orig.date_local
            || row.direction != orig.direction
            || row.classification != orig.classification
            || row.excluded != orig.excluded;
        orig.timestamp = row.timestamp.clone();
        orig.date_local = row.date_local.clone();
        orig.merchant = row.merchant.clone();
        orig.amount_paise = row.amount_paise;
        orig.direction = row.direction;
        orig.classification = row.classification;
        orig.confirmed = true;
        orig.excluded = row.excluded;
        if changed {
            orig.source.origin = Origin::UserCorrected;
        }
    }
    session.target_txn_ids = req.target_txn_ids.clone();
    session.statement_period = req.statement_period.clone();
    session.status = SessionStatus::Ready;

    Ok(json!({
        "transactions": &session.transactions,
        "target_txn_ids": &session.target_txn_ids,
        "status": "ready",
    }))
}

// ---------------------------------------------------------------------------
// POST /api/v1/session/:id/voice  (F03)
// ---------------------------------------------------------------------------

pub async fn set_voice(
    state: &Arc<AppState>,
    ctx: &Ctx,
    id: &str,
    body: Body,
) -> Result<Value, AppError> {
    let mut session = state.store.authorize(id, ctx.auth_header()).await?;
    if session.status != SessionStatus::Review && session.status != SessionStatus::Ready {
        return Err(AppError::new(
            409,
            "INVALID_STATE",
            "Voice can only be changed before the call starts.",
            false,
        ));
    }
    let content_type = ctx.header("content-type").unwrap_or("");
    let ct_lower = content_type.to_ascii_lowercase();
    let provider = state.store.provider().clone();

    if ct_lower.starts_with("multipart/form-data") {
        let fields = parse_multipart(
            body,
            Some(content_type),
            state.config.max_audio_bytes + 64 * 1024,
        )
        .await?;
        let consent = field_str(&fields, "consent_confirmed").unwrap_or("");
        if !matches!(consent, "true" | "1" | "on") {
            return Err(AppError::new(
                400,
                "CONSENT_REQUIRED",
                "Explicit consent_confirmed=true is required for voice cloning.",
                false,
            ));
        }
        let version = field_str(&fields, "consent_version").unwrap_or("").trim();
        if version.is_empty() {
            return Err(AppError::new(
                400,
                "CONSENT_REQUIRED",
                "consent_version is required for voice cloning.",
                false,
            ));
        }
        let adult = field_str(&fields, "adult_self_attested").unwrap_or("");
        if !matches!(adult, "true" | "1" | "on") {
            return Err(AppError::new(
                400,
                "CONSENT_REQUIRED",
                "adult_self_attested=true is required for voice cloning.",
                false,
            ));
        }
        let audio = field_file(&fields, "audio")
            .ok_or_else(|| AppError::bad_request("Multipart field 'audio' is required."))?;
        if audio.bytes.is_empty() {
            return Err(AppError::bad_request("Audio recording is empty."));
        }
        if audio.bytes.len() > state.config.max_audio_bytes {
            return Err(AppError::payload_too_large("Audio exceeds the 3 MB limit."));
        }
        let mime = audio.content_type.clone().unwrap_or_default();
        if !is_audio_mime(&mime) {
            return Err(AppError::unsupported_media("Unsupported audio format."));
        }
        if !provider.clone_enabled() {
            return Err(AppError::new(
                503,
                "CLONE_UNAVAILABLE",
                "Voice cloning is not enabled in this build. Preset voices remain available.",
                false,
            ));
        }
        let lang = session.language.unwrap_or(Language::Hinglish);
        let filename = audio
            .file_name
            .clone()
            .unwrap_or_else(|| "voice.webm".to_string());
        let new_voice = provider
            .create_cloned_voice(&audio.bytes, &filename, &mime, lang)
            .await
            .map_err(|err| {
                map_provider_error(
                    err,
                    AppError::new(
                        422,
                        "CLONE_REJECTED",
                        "That recording didn't pass the voice-quality check. Try a clearer 10-second clip or use a preset voice.",
                        false,
                    ),
                    "Voice cloning is temporarily unavailable. Preset voices remain available.",
                )
            })?;
        if let Some(old) = session.voice_id.replace(new_voice) {
            let _ = provider.delete_cloned_voice(&old).await;
        }
        session.voice_mode = "clone";
        session.clone_available = true;
        return Ok(json!({
            "voice_mode": "clone",
            "persona": session.persona,
            "clone_available": true,
        }));
    }

    if !ct_lower.starts_with("application/json") {
        return Err(AppError::unsupported_media(
            "Send JSON { persona } or multipart audio.",
        ));
    }
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: VoicePresetRequest = parse_json(
        &bytes,
        400,
        "BAD_REQUEST",
        "Request body must be { persona } with a supported preset",
    )?;
    // Switching back to a preset deletes any cloned voice for this session.
    if let Some(old) = session.voice_id.take() {
        let _ = provider.delete_cloned_voice(&old).await;
    }
    session.voice_mode = "preset";
    session.persona = req.persona;
    Ok(json!({
        "voice_mode": "preset",
        "persona": session.persona,
        "clone_available": provider.clone_enabled(),
    }))
}

// ---------------------------------------------------------------------------
// POST /api/v1/call/start  (F04, F14, F07 audio)
// ---------------------------------------------------------------------------

pub async fn call_start(state: &Arc<AppState>, ctx: &Ctx, body: Body) -> Result<Value, AppError> {
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: CallStartRequest = parse_json(
        &bytes,
        400,
        "BAD_REQUEST",
        "Request body must include session_id, language, tone and request_id",
    )?;
    if req.session_id.is_empty()
        || req.session_id.len() > 64
        || req.request_id.is_empty()
        || req.request_id.len() > 100
    {
        return Err(AppError::bad_request(
            "session_id and request_id must be non-empty and within limits.",
        ));
    }

    let mut session = state
        .store
        .authorize(&req.session_id, ctx.auth_header())
        .await?;

    let Some(lang) = Language::parse(&req.language) else {
        return Err(AppError::new(
            422,
            "UNSUPPORTED_LANGUAGE",
            "Language is not enabled in this release. Supported: hinglish, hindi, telugu, english.",
            false,
        ));
    };
    if lang == Language::Tamil && !state.config.enable_tamil {
        return Err(AppError::new(
            422,
            "UNSUPPORTED_LANGUAGE",
            "Tamil is conditional on end-to-end provider tests and is not enabled in this build.",
            false,
        ));
    }

    let hangup_enabled = req.hangup_enabled.unwrap_or(false);
    let fingerprint = json!({
        "language": lang.as_str(),
        "tone": req.tone.as_str(),
        "hangup_enabled": hangup_enabled,
    })
    .to_string();
    if let Some(existing) = session.idempotency.get(&req.request_id) {
        if existing.kind == "start" && existing.fingerprint == fingerprint {
            return Ok(existing.response.clone());
        }
        return Err(AppError::new(
            409,
            "IDEMPOTENCY_CONFLICT",
            "request_id was already used with a different request.",
            false,
        ));
    }

    match session.status {
        SessionStatus::Review => {
            return Err(AppError::new(
                409,
                "REVIEW_REQUIRED",
                "Confirm the transaction review before starting the call.",
                false,
            ));
        }
        SessionStatus::InCall => {
            return Err(AppError::new(
                409,
                "CALL_ALREADY_STARTED",
                "This call has already started.",
                false,
            ));
        }
        SessionStatus::Ready => {}
        _ => {
            return Err(AppError::new(
                409,
                "CALL_ENDED",
                "This call has already ended. Open the summary instead.",
                false,
            ));
        }
    }

    if session.target_txn_ids.is_empty() {
        return Err(AppError::new(
            422,
            "NO_TARGETS",
            "No transactions were selected to discuss. Select at least one transaction or view the neutral summary.",
            false,
        ));
    }

    let first_target = session.target_txn_ids[0].clone();
    let turn_id = new_turn_id();
    session.language = Some(lang);
    session.tone = Some(req.tone);
    session.hangup_enabled = hangup_enabled;
    session.status = SessionStatus::InCall;
    session.current_round = 1;
    session.active_txn_id = Some(first_target.clone());
    session.turn_id = Some(turn_id.clone());
    session.strikes_total = 0;
    session.last_result = None;
    session.export_audio = None;

    let txn = session
        .transactions
        .iter()
        .find(|t| t.id == first_target)
        .cloned()
        .ok_or_else(AppError::internal)?;
    let provider = state.store.provider().clone();
    let reply = make_reply(&provider, &session, 1, turn_id, &txn, req.tone).await;
    let value = to_value(&reply)?;
    session.idempotency.insert(
        req.request_id,
        IdempotencyRecord {
            kind: "start",
            fingerprint,
            response: value.clone(),
        },
    );
    Ok(value)
}

// ---------------------------------------------------------------------------
// POST /api/v1/call/turn  (F04, F05, F14)
// ---------------------------------------------------------------------------

async fn process_turn(
    provider: &ProviderClient,
    session: &mut Session,
    turn_id: &str,
    action: TurnAction,
    text_excuse: &str,
    classification: Option<Classification>,
) -> Result<TurnResponse, AppError> {
    let lang = session.language.unwrap_or(Language::English);
    let tone = session.tone.unwrap_or(Tone::Playful);
    let pack = get_pack(lang);
    let active_id = session
        .active_txn_id
        .clone()
        .ok_or_else(AppError::internal)?;
    let active_idx = session
        .transactions
        .iter()
        .position(|t| t.id == active_id)
        .ok_or_else(AppError::internal)?;
    let active_txn_id = session.transactions[active_idx].id.clone();

    let assessment: Assessment;
    let mut reply_text: String;
    let mut call_ended = false;
    let mut hung_up = false;
    let mut next: Option<CallReply> = None;
    let mut user_classification: Option<Classification> = None;

    match action {
        TurnAction::Respond => {
            if text_excuse.is_empty() {
                return Err(invalid_turn(
                    "text_excuse is required when action is respond.",
                ));
            }
            if text_excuse.chars().count() > 1000 {
                return Err(invalid_turn("text_excuse must be at most 1000 characters."));
            }
            let Some(class) = classification else {
                return Err(invalid_turn(
                    "classification is required when action is respond.",
                ));
            };
            user_classification = Some(class);
            // The user's classification takes precedence for financial totals.
            if session.transactions[active_idx].classification != class {
                session.transactions[active_idx].classification = class;
                session.transactions[active_idx].source.origin = Origin::UserCorrected;
            }
            let txn_snapshot = session.transactions[active_idx].clone();
            assessment = assess_excuse(provider, lang, &txn_snapshot, text_excuse).await;
            reply_text = build_feedback(lang, tone, class);
            // Only self-confirmed impulse acknowledgments count toward the
            // optional dramatic hang-up. Essential/planned/uncertain/skip never do.
            if class == Classification::Impulse {
                session.strikes_total = session.strikes_total.saturating_add(1);
                if session.hangup_enabled && session.strikes_total >= 2 {
                    hung_up = true;
                    call_ended = true;
                    session.status = SessionStatus::Ended;
                    session.ended_reason = Some(EndedReason::HungUp);
                    session.turn_id = None;
                    session.active_txn_id = None;
                    reply_text = format!("{} {}", reply_text, pack.hangup);
                }
            }
        }
        TurnAction::Skip => {
            assessment = Assessment {
                label: Classification::Uncertain,
                reason: pack.assessment_unknown.to_string(),
                source: AssessmentSource::Unknown,
                confidence: None,
            };
            reply_text = pack.skip.to_string();
        }
        TurnAction::End => {
            assessment = Assessment {
                label: Classification::Uncertain,
                reason: pack.assessment_unknown.to_string(),
                source: AssessmentSource::Unknown,
                confidence: None,
            };
            reply_text = pack.end.to_string();
        }
    }

    let round = session.current_round;
    session.turns.push(TurnRecord {
        turn_id: turn_id.to_string(),
        round,
        txn_id: active_txn_id,
        action,
        text_excuse: if action == TurnAction::Respond {
            text_excuse.to_string()
        } else {
            String::new()
        },
        classification: if action == TurnAction::Respond {
            classification
        } else {
            None
        },
        assessment: assessment.clone(),
        reply_text: reply_text.clone(),
        created_at: Instant::now(),
    });

    if action == TurnAction::End {
        session.status = SessionStatus::Ended;
        session.ended_reason = Some(EndedReason::UserEnded);
        session.turn_id = None;
        session.active_txn_id = None;
        call_ended = true;
    } else if !call_ended {
        let next_index = session.current_round as usize;
        if next_index < session.target_txn_ids.len() {
            session.current_round += 1;
            let next_id = session.target_txn_ids[next_index].clone();
            let new_turn = new_turn_id();
            session.active_txn_id = Some(next_id.clone());
            session.turn_id = Some(new_turn.clone());
            let next_txn = session
                .transactions
                .iter()
                .find(|t| t.id == next_id)
                .cloned()
                .ok_or_else(AppError::internal)?;
            let round_now = session.current_round;
            next = Some(make_reply(provider, session, round_now, new_turn, &next_txn, tone).await);
        } else {
            session.status = SessionStatus::Complete;
            session.ended_reason = Some(EndedReason::Completed);
            session.turn_id = None;
            session.active_txn_id = None;
            call_ended = true;
            reply_text = format!("{} {}", reply_text, pack.completed);
        }
    }

    let audio =
        synthesize_for_session(provider, session, &reply_text, tone, session.persona, true).await;

    let response = TurnResponse {
        user_transcript: if action == TurnAction::Respond {
            text_excuse.to_string()
        } else {
            String::new()
        },
        assessment,
        user_classification,
        strikes_total: session.strikes_total,
        call_ended,
        hung_up,
        next,
        reply_text,
        audio,
    };
    session.last_result = Some(response.clone());
    Ok(response)
}

pub async fn call_turn(state: &Arc<AppState>, ctx: &Ctx, body: Body) -> Result<Value, AppError> {
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: CallTurnRequest = parse_json(
        &bytes,
        400,
        "BAD_REQUEST",
        "Request body must include session_id, turn_id, request_id and action",
    )?;
    if req.session_id.is_empty()
        || req.session_id.len() > 64
        || req.turn_id.is_empty()
        || req.turn_id.len() > 64
        || req.request_id.is_empty()
        || req.request_id.len() > 100
    {
        return Err(AppError::bad_request(
            "session_id, turn_id and request_id must be non-empty and within limits.",
        ));
    }
    let text_excuse = req
        .text_excuse
        .clone()
        .unwrap_or_default()
        .trim()
        .to_string();
    let classification = req.classification;
    let action = req.action;

    let mut session = state
        .store
        .authorize(&req.session_id, ctx.auth_header())
        .await?;

    let fingerprint = json!({
        "turn_id": req.turn_id,
        "action": action,
        "text_excuse": text_excuse,
        "classification": classification,
    })
    .to_string();
    if let Some(existing) = session.idempotency.get(&req.request_id) {
        if existing.kind == "turn" && existing.fingerprint == fingerprint {
            return Ok(existing.response.clone());
        }
        return Err(AppError::new(
            409,
            "IDEMPOTENCY_CONFLICT",
            "request_id was already used with a different request.",
            false,
        ));
    }

    match session.status {
        SessionStatus::Review => {
            return Err(AppError::new(
                409,
                "REVIEW_REQUIRED",
                "Confirm the transaction review before starting the call.",
                false,
            ));
        }
        SessionStatus::Ready => {
            return Err(AppError::new(
                409,
                "INVALID_STATE",
                "The call has not started yet.",
                false,
            ));
        }
        SessionStatus::InCall => {}
        _ => {
            return Err(AppError::new(
                409,
                "CALL_ENDED",
                "This call has ended. Open the summary instead.",
                false,
            ));
        }
    }
    if session.in_flight {
        return Err(AppError::new(
            409,
            "CONCURRENT_REQUEST",
            "Another turn is already being processed. Please wait.",
            true,
        ));
    }
    if session.turn_id.as_deref() != Some(req.turn_id.as_str()) {
        return Err(AppError::new(
            409,
            "STALE_TURN",
            "This question is no longer active. Reload the current question.",
            false,
        ));
    }

    session.in_flight = true;
    let provider = state.store.provider().clone();
    let outcome = process_turn(
        &provider,
        &mut session,
        &req.turn_id,
        action,
        &text_excuse,
        classification,
    )
    .await;
    session.in_flight = false;
    let response = outcome?;

    let value = to_value(&response)?;
    session.idempotency.insert(
        req.request_id,
        IdempotencyRecord {
            kind: "turn",
            fingerprint,
            response: value.clone(),
        },
    );
    while session.idempotency.len() > 50 {
        let Some(oldest) = session.idempotency.keys().next().cloned() else {
            break;
        };
        session.idempotency.remove(&oldest);
    }
    Ok(value)
}

// ---------------------------------------------------------------------------
// POST /api/v1/call/transcribe  (F04 voice input)
// ---------------------------------------------------------------------------

pub async fn call_transcribe(
    state: &Arc<AppState>,
    ctx: &Ctx,
    body: Body,
) -> Result<Value, AppError> {
    let fields = parse_multipart(
        body,
        ctx.header("content-type"),
        state.config.max_audio_bytes + 64 * 1024,
    )
    .await?;
    let session_id = field_str(&fields, "session_id")
        .map(|s| s.trim())
        .filter(|s| !s.is_empty())
        .ok_or_else(|| AppError::bad_request("Multipart field 'session_id' is required."))?;
    let session = state.store.authorize(session_id, ctx.auth_header()).await?;
    if session.status != SessionStatus::InCall {
        return Err(AppError::new(
            409,
            "INVALID_STATE",
            "Transcription is only available during an active call.",
            false,
        ));
    }
    let audio = field_file(&fields, "audio")
        .ok_or_else(|| AppError::bad_request("Multipart field 'audio' is required."))?;
    if audio.bytes.is_empty() {
        return Err(AppError::bad_request("Audio recording is empty."));
    }
    if audio.bytes.len() > state.config.max_audio_bytes {
        return Err(AppError::payload_too_large("Audio exceeds the 3 MB limit."));
    }
    let mime = audio.content_type.clone().unwrap_or_default();
    if !is_audio_mime(&mime) {
        return Err(AppError::unsupported_media("Unsupported audio format."));
    }

    let provider = state.store.provider().clone();
    if !provider.is_live() {
        // Saaras is not configured: never guess a transcript.
        return Err(AppError::new(
            503,
            "PROVIDER_UNAVAILABLE",
            "Speech recognition is not available in this local build. Type your answer instead.",
            true,
        ));
    }

    let lang = session.language.unwrap_or(Language::English);
    let keyterms: Vec<String> = session
        .active_txn_id
        .as_ref()
        .and_then(|id| session.transactions.iter().find(|t| &t.id == id))
        .map(|t| vec![t.merchant.clone()])
        .unwrap_or_default();
    let filename = audio
        .file_name
        .clone()
        .unwrap_or_else(|| "answer.webm".to_string());
    let result = provider
        .transcribe(&audio.bytes, &filename, &mime, lang, &keyterms)
        .await
        .map_err(|err| {
            map_provider_error(
                err,
                AppError::new(
                    422,
                    "UNREADABLE_AUDIO",
                    "Could not transcribe that recording. Try again or type your answer.",
                    false,
                ),
                "Speech recognition is temporarily unavailable. Type your answer instead.",
            )
        })?;
    Ok(json!({
        "transcript": result.transcript,
        "language": lang.as_str(),
    }))
}

// ---------------------------------------------------------------------------
// GET /api/v1/autopsy/:id  (totals + F07 export audio)
// ---------------------------------------------------------------------------

pub async fn get_autopsy(state: &Arc<AppState>, ctx: &Ctx, id: &str) -> Result<Value, AppError> {
    let mut session = state.store.authorize(id, ctx.auth_header()).await?;
    match session.status {
        SessionStatus::Review => {
            return Err(AppError::new(
                409,
                "REVIEW_REQUIRED",
                "Confirm the transaction review first.",
                false,
            ));
        }
        SessionStatus::InCall => {
            return Err(AppError::new(
                409,
                "CALL_IN_PROGRESS",
                "Finish or end the call before opening the summary.",
                false,
            ));
        }
        _ => {}
    }
    let mut autopsy = compute_autopsy(&AutopsySource {
        transactions: &session.transactions,
        statement_period: session.statement_period.clone(),
        language: session.language,
    })
    .ok_or_else(AppError::internal)?;

    let provider = state.store.provider().clone();
    if provider.is_live() && session.export_audio.is_none() {
        if let Some(worst) = autopsy.worst_txn.clone() {
            let lang = session.language.unwrap_or(Language::English);
            let tone = session.tone.unwrap_or(Tone::Playful);
            // Export audio must be preset voice, never the user's clone.
            let persona = if session.voice_mode == "clone" {
                Persona::FutureYou
            } else {
                session.persona
            };
            let text = build_export_roast(
                lang,
                worst.amount_paise,
                &worst.merchant,
                worst.date_local.as_deref(),
            );
            if let Ok(audio) = provider.synthesize(&text, lang, persona, tone).await {
                let within_limit = audio.duration_ms.map(|d| d <= 15_000).unwrap_or(true);
                if within_limit {
                    session.export_audio = Some(audio);
                }
            }
        }
    }
    autopsy.export_audio = session.export_audio.clone();
    to_value(&autopsy)
}

// ---------------------------------------------------------------------------
// POST /api/v1/session/:id/savings  (F12)
// ---------------------------------------------------------------------------

pub async fn save_savings(
    state: &Arc<AppState>,
    ctx: &Ctx,
    id: &str,
    body: Body,
) -> Result<Value, AppError> {
    let mut session = state.store.authorize(id, ctx.auth_header()).await?;
    match session.status {
        SessionStatus::Review => {
            return Err(AppError::new(
                409,
                "REVIEW_REQUIRED",
                "Confirm the transaction review first.",
                false,
            ));
        }
        SessionStatus::InCall => {
            return Err(AppError::new(
                409,
                "CALL_IN_PROGRESS",
                "Finish or end the call before saving a plan.",
                false,
            ));
        }
        _ => {}
    }
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: SavingsRequest =
        parse_json(&bytes, 422, "INVALID_SAVINGS", "Invalid savings request")?;
    let habit = req.habit.trim().to_string();
    if habit.is_empty() || habit.chars().count() > 160 {
        return Err(invalid_savings("habit must be 1-160 characters."));
    }
    if !(0..=MAX_BASELINE_PAISE).contains(&req.monthly_discretionary_paise) {
        return Err(invalid_savings("monthly_discretionary_paise out of range."));
    }
    if !(0..=10000).contains(&req.reduction_bps) {
        return Err(invalid_savings(
            "reduction_bps must be between 0 and 10000.",
        ));
    }
    let result = compute_savings(&SavingsInput {
        monthly_discretionary_paise: req.monthly_discretionary_paise,
        reduction_bps: req.reduction_bps,
        assumption_source: req.assumption_source,
        habit,
    })
    .map_err(invalid_savings)?;
    session.savings = Some(result.clone());
    to_value(&result)
}

// ---------------------------------------------------------------------------
// PATCH /api/v1/session/:id/transactions/:txn_id/classification  (F05 override)
// ---------------------------------------------------------------------------

pub async fn override_classification(
    state: &Arc<AppState>,
    ctx: &Ctx,
    id: &str,
    txn_id: &str,
    body: Body,
) -> Result<Value, AppError> {
    let mut session = state.store.authorize(id, ctx.auth_header()).await?;
    match session.status {
        SessionStatus::InCall | SessionStatus::Complete | SessionStatus::Ended => {}
        _ => {
            return Err(AppError::new(
                409,
                "INVALID_STATE",
                "Classifications can only be changed during or after the call.",
                false,
            ));
        }
    }
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: OverrideClassificationRequest =
        parse_json(&bytes, 422, "INVALID_OVERRIDE", "Invalid override")?;
    let Some(txn) = session.transactions.iter_mut().find(|t| t.id == txn_id) else {
        return Err(AppError::not_found("Transaction not found."));
    };
    if !txn.confirmed || txn.excluded || txn.direction != Direction::Debit {
        return Err(AppError::new(
            422,
            "INVALID_OVERRIDE",
            "Only included confirmed debit transactions can be reclassified.",
            false,
        ));
    }
    if txn.classification != req.classification {
        txn.classification = req.classification;
        txn.source.origin = Origin::UserCorrected;
    }
    let autopsy = compute_autopsy(&AutopsySource {
        transactions: &session.transactions,
        statement_period: session.statement_period.clone(),
        language: session.language,
    })
    .ok_or_else(AppError::internal)?;
    let updated = session
        .transactions
        .iter()
        .find(|t| t.id == txn_id)
        .cloned()
        .ok_or_else(AppError::internal)?;
    Ok(json!({
        "transaction": updated,
        "confirmed_discretionary_paise": autopsy.confirmed_discretionary_paise,
        "confirmed_impulse_paise": autopsy.confirmed_impulse_paise,
    }))
}

// ---------------------------------------------------------------------------
// POST /api/v1/session/:id/translate  (F06 Mayura helper)
// ---------------------------------------------------------------------------

pub async fn translate_habit(
    state: &Arc<AppState>,
    ctx: &Ctx,
    id: &str,
    body: Body,
) -> Result<Value, AppError> {
    let session = state.store.authorize(id, ctx.auth_header()).await?;
    match session.status {
        SessionStatus::Ready | SessionStatus::Complete | SessionStatus::Ended => {}
        _ => {
            return Err(AppError::new(
                409,
                "INVALID_STATE",
                "Translation is available after the review is confirmed.",
                false,
            ));
        }
    }
    let bytes = read_body_limited(body, state.config.max_json_bytes).await?;
    let req: TranslateRequest = parse_json(
        &bytes,
        422,
        "INVALID_TRANSLATION",
        "Invalid translation request",
    )?;
    let text = req.text.trim().to_string();
    if text.is_empty() || text.chars().count() > 160 {
        return Err(AppError::new(
            422,
            "INVALID_TRANSLATION",
            "Text must be 1-160 characters.",
            false,
        ));
    }
    // Never translate protected numbers or currency tokens blindly.
    if text
        .chars()
        .any(|c| c.is_ascii_digit() || c == '₹' || c == '$' || c == '%')
    {
        return Err(AppError::new(
            422,
            "TRANSLATION_UNSAFE",
            "Remove numbers and currency symbols before translating so protected values are never altered.",
            false,
        ));
    }
    let Some(target) = Language::parse(&req.target_language) else {
        return Err(AppError::new(
            422,
            "UNSUPPORTED_LANGUAGE",
            "Target language is not supported.",
            false,
        ));
    };
    if target == Language::Tamil && !state.config.enable_tamil {
        return Err(AppError::new(
            422,
            "UNSUPPORTED_LANGUAGE",
            "Tamil is not enabled in this build.",
            false,
        ));
    }
    let provider = state.store.provider().clone();
    if !provider.is_live() {
        return Err(AppError::new(
            503,
            "PROVIDER_UNAVAILABLE",
            "Translation is not available in this local build. Your habit stays in your own words.",
            true,
        ));
    }
    let translated = provider.translate(&text, target).await.map_err(|err| {
        map_provider_error(
            err,
            AppError::new(
                422,
                "INVALID_TRANSLATION",
                "Could not translate that text.",
                false,
            ),
            "Translation is temporarily unavailable.",
        )
    })?;
    Ok(json!({
        "translated_text": translated,
        "target_language": target.as_str(),
        "provider": "mayura",
    }))
}

// ---------------------------------------------------------------------------
// DELETE /api/v1/session/:id  (F15)
// ---------------------------------------------------------------------------

pub async fn delete_session(state: &Arc<AppState>, ctx: &Ctx, id: &str) -> Result<Value, AppError> {
    let session = state.store.authorize(id, ctx.auth_header()).await?;
    let session_id = session.id.clone();
    drop(session); // release the per-session lock before deleting it
    let cleanup = state.store.delete(&session_id).await;
    Ok(json!({ "deleted": true, "provider_cleanup": cleanup }))
}
