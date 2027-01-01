use crate::config::Config;

pub struct Application;

impl Application {
    pub fn build(config: Config) -> Result<Self, String> {}

    async fn run_until_stopped(&self) -> io::Result<()> {
        // put axum::serve() in here
    }
}
