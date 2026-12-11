use serde::{Deserialize, Serialize};
use serde_with::{DisplayFromStr, serde_as};
use tracing::Level;

pub fn load_config() -> Result<Config, figment::Error> {
    Ok(Config::default())
}

/// A collection of config values for the application.
#[serde_as]
#[derive(Serialize, Deserialize)]
pub struct Config {
    /// The default log level.
    #[serde_as(as = "DisplayFromStr")]
    log_level: Level,
    /// The server's port where the REST API will run.
    port: u16,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            log_level: Level::INFO,
            port: 8080,
        }
    }
}

#[derive(thiserror::Error, Debug)]
pub enum ConfigError {
    /// runtime path invalid.
    #[error("Invalid runtime path")]
    InvalidPath(#[from] path_lib::Error),
}
