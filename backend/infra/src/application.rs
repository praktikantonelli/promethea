use crate::config::Config;
use axum::Router;
use inbound::routes::create_router;

/// The whole application of promethea, bundles a router, a server and everything else.
pub struct Application {
    /// The HTTP router of promethea
    router: Router,
}

impl Application {
    pub fn build(config: Config) -> Result<Self, String> {
        let router = create_router();

        Ok(Self { router })
    }

    async fn run_until_stopped(&self) -> io::Result<()> {
        // put axum::serve() in here
    }
}
