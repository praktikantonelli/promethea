use application::RepositoryPort;
use sqlx::sqlite::{SqlitePool, SqlitePoolOptions};
use tracing::info;

/// The adapter that implements the repository contract.
#[derive(Clone, Debug)]
pub struct RepositoryAdapter {
    pool: SqlitePool,
}

impl RepositoryAdapter {
    pub fn new(database_url: &str) -> Result<Self, RepositoryError> {
        let options = todo!();
        let pool = todo!();

        Ok(Self { pool })
    }
}

impl RepositoryPort for RepositoryAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In repository adapter!");
    }
}

enum RepositoryError {
    Open,
}
