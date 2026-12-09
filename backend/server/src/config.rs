use serde::{Deserialize, Serialize};
use tracing::Level;
pub fn load_config() -> Result<Config, figment::Error> {}

/// A collection of config values for the application.
#[derive(Serialize, Deserialize)]
struct Config {
    /// The default log level.
    log_level: Level,
    /// The server's port where the REST API will run.
    port: u16,
}
