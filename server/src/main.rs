// Entry point. Reads configuration from environment variables, starts the
// Axum server and the session cleanup task.

use std::net::SocketAddr;

use brokeyou_server::app::{build_app, API_VERSION, IMPLEMENTED_FEATURES};
use brokeyou_server::config::AppConfig;
use tokio::net::TcpListener;

#[tokio::main]
async fn main() {
    let _ = dotenvy::dotenv();
    let config = AppConfig::from_env();
    let host = config.host.clone();
    let port = config.port;
    let log_requests = config.log_requests;

    let (router, state) = build_app(config);
    let cleanup = state.store.spawn_cleanup();

    let addr = format!("{host}:{port}");
    let listener = match TcpListener::bind(&addr).await {
        Ok(listener) => listener,
        Err(err) => {
            eprintln!("Failed to bind {addr}: {err}");
            std::process::exit(1);
        }
    };
    let local_addr = listener
        .local_addr()
        .unwrap_or_else(|_| SocketAddr::from(([0, 0, 0, 0], port)));

    if log_requests {
        println!(
            "{}",
            serde_json::json!({
                "event": "listening",
                "host": host,
                "port": local_addr.port(),
                "mode": "local-deterministic",
                "version": API_VERSION,
                "features": IMPLEMENTED_FEATURES,
            })
        );
    }

    let server = axum::serve(
        listener,
        router.into_make_service_with_connect_info::<SocketAddr>(),
    )
    .with_graceful_shutdown(shutdown_signal(log_requests));

    if let Err(err) = server.await {
        eprintln!("Server error: {err}");
    }
    cleanup.abort();
}

async fn shutdown_signal(log_requests: bool) {
    let ctrl_c = async {
        let _ = tokio::signal::ctrl_c().await;
    };

    #[cfg(unix)]
    let terminate = async {
        if let Ok(mut sig) =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
        {
            sig.recv().await;
        }
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        _ = ctrl_c => {},
        _ = terminate => {},
    }
    if log_requests {
        println!("{}", serde_json::json!({ "event": "shutdown" }));
    }
}
