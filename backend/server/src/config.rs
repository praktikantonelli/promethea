//! This library deals with reading runtime config values required for the web server to function.
//! It initially writes a default config file to the file system and then uses the values from that
//! file to configure things like the port and log level of the server. It optionally also takes
//! environment variables into account.
use figment::{
    Figment,
    providers::{Env, Format as _, Json, Serialized},
};
use path_lib::App;
use serde::{Deserialize, Serialize};
use std::io::Error as IOError;
use std::io::ErrorKind::AlreadyExists as AlreadyExistsError;
use std::{
    fs::{File, create_dir_all},
    io::Write as _,
};
use tracing::Level;

/// Creates the runtime config by merging the default values with the config file and environment
/// variables.
///
/// The highest precedence is given to environment variables, which are prefixed with `PROMETHEA_APP_`, i.e., to override the port, set the environment variable `PROMETHEA_APP_PORT`.
///
/// # Errors
/// Returns an error if the config cannot be created, for example because the runtime path is
/// invalid.
#[inline]
#[allow(clippy::result_large_err, reason = "rarely used")]
#[allow(clippy::print_stdout, reason = "runs before tracing is set up")]
pub fn load_config() -> Result<Config, ConfigError> {
    let app_base = App::new("promethea")?;
    let config_path = app_base.config();

    // create default config
    let default_config = Config::default();
    let serialized = serde_json::to_string(&default_config)?;

    // create config with default value if file does not exist yet
    let config_file_path = config_path.join("config.json");
    if let Err(e) = create_dir_all(config_path)
        && e.kind() != AlreadyExistsError
    {
        return Err(e.into());
    }
    if let Ok(mut f) = File::create_new(&config_file_path) {
        f.write_all(serialized.as_bytes())?;
    }

    Ok(Figment::new()
        .merge(Serialized::defaults(Config::default()))
        .merge(Json::file(config_file_path))
        .merge(Env::prefixed("PROMETHEA_APP_"))
        .extract()?)
}

/// A collection of config values for the application.
#[derive(Serialize, Deserialize, Copy, Clone, Debug)]
pub struct Config {
    /// The default log level.
    #[serde(with = "display_from_str")]
    log_level: Level,
    /// The server's port where the REST API will run.
    port: u16,
}

impl Config {
    /// Getter method for the configured port.
    #[inline]
    #[must_use]
    pub const fn get_port(&self) -> u16 {
        self.port
    }

    /// Getter method for the maximum log level.
    #[inline]
    #[must_use]
    pub const fn get_log_level(&self) -> Level {
        self.log_level
    }
}

impl Default for Config {
    #[inline]
    fn default() -> Self {
        Self {
            log_level: Level::DEBUG,
            port: 8080,
        }
    }
}

/// Errors arising from dealing with the runtmie config.
#[derive(thiserror::Error, Debug)]
pub enum ConfigError {
    /// runtime path invalid.
    #[error("Invalid runtime path")]
    InvalidPath(#[from] path_lib::Error),
    /// serialization failed.
    #[error("Failed to serialize config")]
    Serialize(#[from] serde_json::Error),
    /// writing the config file failed.
    #[error("Failed to write config file")]
    Write(#[from] IOError),
    /// deserialization failed.
    #[error("Failed to deserializie config")]
    Deserialize(#[from] figment::Error),
}

/// module containing same logic as `serde_with`, to serialize and deserialize enum variants.
#[allow(clippy::inline_modules, reason = "used only here")]
mod display_from_str {
    use serde::de::Error as serde_Error;
    use serde::{Deserialize as _, Deserializer, Serializer};
    use std::{fmt::Display, str::FromStr};

    #[allow(unreachable_pub, reason = "only used here")]
    /// Serializes any value that implements the `Display` trait.
    pub fn serialize<T, S>(value: &T, serializer: S) -> Result<S::Ok, S::Error>
    where
        T: Display,
        S: Serializer,
    {
        serializer.collect_str(value)
    }

    #[allow(unreachable_pub, reason = "only used here")]
    /// Deserializes any value that implements the `FromStr` trait.
    pub fn deserialize<'de, T, D>(deserializer: D) -> Result<T, D::Error>
    where
        T: FromStr,
        T::Err: Display,
        D: Deserializer<'de>,
    {
        String::deserialize(deserializer)?
            .parse()
            .map_err(serde_Error::custom)
    }
}
