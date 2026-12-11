//! Sample backend code.
use config::{ConfigError, load_config};
use inbound::serve;
use std::io::Error as IOError;
use std::net::SocketAddr;
use tracing::Level;

#[tokio::main]
#[allow(clippy::result_large_err, reason = "rarely used")]
async fn main() -> Result<(), PrometheaError> {
    tracing_subscriber::fmt()
        .with_max_level(Level::DEBUG)
        .init();

    let server_config = load_config()?;

    let address = SocketAddr::from(([127, 0, 0, 1], 8080));

    serve(address).await?;
    Ok(())
}

/// A custom error type.
#[derive(pretty_error_debug::Debug, thiserror::Error)]
enum PrometheaError {
    /// could not bind socket.
    #[error("Could not bind TCP listener: {0}")]
    Bind(#[from] IOError),
    /// could not load runtime config.
    #[error("Could not load config: {0}")]
    Config(#[from] ConfigError),
}
