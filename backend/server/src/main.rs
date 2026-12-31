//! Sample backend code.
use inbound::build_server;
use infra::config::load_config;
use std::io::Error as IOError;
use std::net::SocketAddr;
use tracing::info;

#[tokio::main]
#[allow(clippy::result_large_err, reason = "rarely used")]
async fn main() -> Result<(), PrometheaError> {
    let server_config = load_config()?;
    let port = server_config.get_port();
    let trace_level = server_config.get_log_level();

    tracing_subscriber::fmt().with_max_level(trace_level).init();

    let address = SocketAddr::from(([127, 0, 0, 1], port));

    info!(
        "Starting web server at http://localhost:{} with trace level {}",
        port,
        trace_level.to_string()
    );

    let server = build_server(config);
    serve(address).await?;
    info!("Server shutdown completed");

    // let configuration = get_configuration()?;
    //
    // let server = build(configuration).await?;
    //
    // server.await?;
    // Ok(())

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
