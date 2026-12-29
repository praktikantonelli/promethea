use application::{RepositoryError, RepositoryPort};
use sqlx::sqlite::{SqliteConnectOptions, SqlitePool};
use tracing::info;

/// The adapter that implements the repository contract.
#[derive(Clone, Debug)]
pub struct RepositoryAdapter {
    /// pooled connection to the repository.
    pool: SqlitePool,
}

impl RepositoryAdapter {
    /// Create a new repository adapter instance with a connection pool. Creates the repository if
    /// it does not exists yet.
    ///
    /// # Errors
    /// Fails if the pool cannot establish a connection, or if running the migrations fails.
    #[inline]
    pub async fn new(database_url: &str) -> Result<Self, RepositoryError> {
        let options = SqliteConnectOptions::new()
            .foreign_keys(true)
            .filename(database_url)
            .create_if_missing(true);
        let pool = SqlitePool::connect_with(options).await.map_err(|error| {
            RepositoryError::PoolCreation {
                message: error.to_string(),
            }
        })?;

        sqlx::migrate!()
            .run(&pool)
            .await
            .map_err(|error| RepositoryError::Migration {
                message: error.to_string(),
            })?;

        Ok(Self { pool })
    }
}

impl RepositoryPort for RepositoryAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In repository adapter!");
    }
}
