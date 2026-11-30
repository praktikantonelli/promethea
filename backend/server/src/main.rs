//! Sample backend code.
use axum::serve;
use inbound::routes::router;
use std::io::Error as IOError;
use tokio::net::TcpListener;
use tracing::{Level, info};

#[tokio::main]
async fn main() -> Result<(), PrometheaError> {
    tracing_subscriber::fmt()
        .with_max_level(Level::DEBUG)
        .init();
    let app = router();

    // In a real application you would most likely read the configuration from a config file.
    let listener = TcpListener::bind("127.0.0.1:8080")
        .await
        .map_err(PrometheaError::Bind)?;

    if let Ok(addr) = listener.local_addr() {
        info!("Listening on http://{addr}/");
    }
    serve(listener, app).await.map_err(PrometheaError::Run)
}

/// A custom error type.
#[derive(pretty_error_debug::Debug, thiserror::Error)]
enum PrometheaError {
    /// could not bind socket.
    #[error("Could not bind TCP listener: {0}")]
    Bind(#[source] IOError),
    /// could not run server.
    #[error("Could not run HTTP server: {0}")]
    Run(#[source] IOError),
}
