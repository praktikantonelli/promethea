use crate::{config::Config, state::AppState};
use axum::Router;
use inbound::routes::create_router;
use std::net::SocketAddr;
use tokio::net::TcpListener;

/// The whole application of promethea, bundles a router, a server and everything else.
pub struct Application {
    /// The HTTP router of promethea.
    router: Router,
    /// The listener for network calls.
    listener: TcpListener,
    /// The state for each HTTP request.
    state: AppState,
}

impl Application {
    pub async fn build(config: Config) -> Result<Self, String> {
        let router = create_router();

        let port = config.get_port();
        let address = SocketAddr::from(([127, 0, 0, 1], port));
        let listener = TcpListener::bind(address).await?;

        Ok(Self { router, listener })
    }

    async fn run_until_stopped(&self) -> io::Result<()> {
        // put axum::serve() in here
    }
}
