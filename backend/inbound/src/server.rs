#[cfg(not(unix))]
use std::future::pending;
use std::{io, net::SocketAddr};
use tokio::net::TcpListener;
use tokio::signal;
use tracing::info;

use crate::routes::create_router;

/// Sets up the axum server.
///
/// # Errors
/// This function may fail if the provided socket address is unavailable.
#[inline]
pub async fn serve(address: SocketAddr) -> io::Result<()> {
    let listener = TcpListener::bind(address).await?;

    axum::serve(listener, create_router())
        .with_graceful_shutdown(shutdown_signal())
        .await
}

/// Listens asynchronously to the shutdown signal (Ctrl+C).
#[allow(clippy::expect_used, reason = "most ergonomic")]
async fn shutdown_signal() {
    let ctrl_c = async {
        signal::ctrl_c()
            .await
            .expect("failed to install Ctrl+C handler");
    };

    #[cfg(unix)]
    let terminate = async {
        signal::unix::signal(signal::unix::SignalKind::terminate())
            .expect("failed to install signal handler")
            .recv()
            .await;
    };

    #[cfg(not(unix))]
    let terminate = pending::<()>();

    tokio::select! {
        () = ctrl_c => {},
        () = terminate => {}
    }
    info!("Shutdown signal received");
}
