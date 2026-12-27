#![allow(dead_code)]

pub mod mock;

use std::net::SocketAddr;
use std::sync::Arc;

use brokeyou_server::app::{build_app, AppState};
use brokeyou_server::config::AppConfig;
use reqwest::header::HeaderMap;
use reqwest::multipart::Form;
use reqwest::{Client, Method};
use serde_json::{json, Value};
use tokio::net::TcpListener;

pub struct TestServer {
    pub base: String,
    pub client: Client,
    pub state: Arc<AppState>,
    handle: tokio::task::JoinHandle<()>,
}

impl Drop for TestServer {
    fn drop(&mut self) {
        self.handle.abort();
    }
}

pub struct Resp {
    pub status: u16,
    pub json: Value,
    pub headers: HeaderMap,
}

impl Resp {
    pub fn code(&self) -> &str {
        self.json["error"]["code"].as_str().unwrap_or("")
    }
}

impl TestServer {
    pub async fn start(config: AppConfig) -> Self {
        let (router, state) = build_app(config);
        let listener = TcpListener::bind("127.0.0.1:0").await.expect("bind");
        let addr = listener.local_addr().expect("local addr");
        let handle = tokio::spawn(async move {
            let _ = axum::serve(
                listener,
                router.into_make_service_with_connect_info::<SocketAddr>(),
            )
            .await;
        });
        Self {
            base: format!("http://{addr}/api/v1"),
            client: Client::new(),
            state,
            handle,
        }
    }

    pub async fn start_default() -> Self {
        Self::start(AppConfig::for_tests()).await
    }

    async fn finish(res: reqwest::Response) -> Resp {
        let status = res.status().as_u16();
        let headers = res.headers().clone();
        let text = res.text().await.unwrap_or_default();
        let json = serde_json::from_str(&text).unwrap_or(Value::Null);
        Resp {
            status,
            json,
            headers,
        }
    }

    pub async fn send(
        &self,
        method: Method,
        path: &str,
        token: Option<&str>,
        body: Option<Value>,
    ) -> Resp {
        let mut req = self
            .client
            .request(method, format!("{}{}", self.base, path));
        if let Some(t) = token {
            req = req.bearer_auth(t);
        }
        if let Some(b) = body {
            req = req.json(&b);
        }
        Self::finish(req.send().await.expect("request failed")).await
    }

    pub async fn get(&self, path: &str) -> Resp {
        self.send(Method::GET, path, None, None).await
    }

    pub async fn post(&self, path: &str, token: Option<&str>, body: Option<Value>) -> Resp {
        self.send(Method::POST, path, token, body).await
    }

    pub async fn patch(&self, path: &str, token: Option<&str>, body: Option<Value>) -> Resp {
        self.send(Method::PATCH, path, token, body).await
    }

    pub async fn delete(&self, path: &str, token: Option<&str>) -> Resp {
        self.send(Method::DELETE, path, token, None).await
    }

    pub async fn send_raw(
        &self,
        method: Method,
        path: &str,
        content_type: &str,
        body: &str,
    ) -> Resp {
        let req = self
            .client
            .request(method, format!("{}{}", self.base, path))
            .header("content-type", content_type)
            .body(body.to_string());
        Self::finish(req.send().await.expect("request failed")).await
    }

    pub async fn send_multipart(&self, path: &str, token: Option<&str>, form: Form) -> Resp {
        let mut req = self
            .client
            .post(format!("{}{}", self.base, path))
            .multipart(form);
        if let Some(t) = token {
            req = req.bearer_auth(t);
        }
        Self::finish(req.send().await.expect("request failed")).await
    }
}

#[derive(Clone)]
pub struct ParsedSession {
    pub session_id: String,
    pub session_token: String,
    pub transactions: Vec<Value>,
    pub statement_period: Value,
}

pub async fn create_session(server: &TestServer, sample_id: &str) -> ParsedSession {
    let res = server
        .post(
            "/parse-statement",
            None,
            Some(json!({ "sample_id": sample_id })),
        )
        .await;
    assert_eq!(res.status, 200, "parse failed: {}", res.json);
    ParsedSession {
        session_id: res.json["session_id"]
            .as_str()
            .expect("session_id")
            .to_string(),
        session_token: res.json["session_token"]
            .as_str()
            .expect("session_token")
            .to_string(),
        transactions: res.json["transactions"]
            .as_array()
            .expect("transactions")
            .clone(),
        statement_period: res.json["statement_period"].clone(),
    }
}

#[derive(Default)]
pub struct ReviewOpts<'a> {
    pub targets: &'a [&'a str],
    pub classify: &'a [(&'a str, &'a str)],
    pub exclude: &'a [&'a str],
    pub edits: &'a [(&'a str, Value)],
    pub statement_period: Option<Value>,
}

pub fn review_payload(transactions: &[Value], opts: &ReviewOpts<'_>) -> Value {
    let rows: Vec<Value> = transactions
        .iter()
        .map(|t| {
            let id = t["id"].as_str().expect("id");
            let classification = opts
                .classify
                .iter()
                .find(|(k, _)| *k == id)
                .map(|(_, v)| *v)
                .unwrap_or_else(|| t["classification"].as_str().expect("classification"));
            let excluded = opts.exclude.contains(&id) || t["excluded"].as_bool().unwrap_or(false);
            let mut row = json!({
                "id": id,
                "amount_paise": t["amount_paise"],
                "merchant": t["merchant"],
                "timestamp": t["timestamp"],
                "date_local": t["date_local"],
                "direction": t["direction"],
                "classification": classification,
                "excluded": excluded,
            });
            if let Some((_, patch)) = opts.edits.iter().find(|(k, _)| *k == id) {
                for (k, v) in patch.as_object().expect("patch object") {
                    row[k] = v.clone();
                }
            }
            row
        })
        .collect();
    let period = opts
        .statement_period
        .clone()
        .unwrap_or_else(|| json!({ "start": "2026-11-26", "end": "2026-12-25" }));
    json!({
        "transactions": rows,
        "target_txn_ids": opts.targets,
        "statement_period": period,
    })
}

pub async fn review(server: &TestServer, s: &ParsedSession, payload: Value) -> Resp {
    server
        .patch(
            &format!("/session/{}/review", s.session_id),
            Some(&s.session_token),
            Some(payload),
        )
        .await
}

pub async fn ready_session(server: &TestServer, targets: &[&str]) -> ParsedSession {
    let session = create_session(server, "hostel_late_night").await;
    let payload = review_payload(
        &session.transactions,
        &ReviewOpts {
            targets,
            ..Default::default()
        },
    );
    let res = review(server, &session, payload).await;
    assert_eq!(res.status, 200, "review failed: {}", res.json);
    session
}

pub async fn start_call(
    server: &TestServer,
    s: &ParsedSession,
    language: &str,
    tone: &str,
    request_id: &str,
) -> Resp {
    server
        .post(
            "/call/start",
            Some(&s.session_token),
            Some(json!({
                "session_id": s.session_id,
                "language": language,
                "tone": tone,
                "request_id": request_id,
            })),
        )
        .await
}

pub async fn turn(
    server: &TestServer,
    s: &ParsedSession,
    turn_id: &str,
    request_id: &str,
    action: &str,
    text: Option<&str>,
    classification: Option<&str>,
) -> Resp {
    server
        .post(
            "/call/turn",
            Some(&s.session_token),
            Some(json!({
                "session_id": s.session_id,
                "turn_id": turn_id,
                "request_id": request_id,
                "text_excuse": text,
                "classification": classification,
                "action": action,
            })),
        )
        .await
}
