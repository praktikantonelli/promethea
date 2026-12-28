use application::RepositoryPort;
use sqlx::sqlite::SqlitePool;
use tracing::info;

/// The adapter that implements the repository contract.
#[derive(Clone, Debug)]
pub struct RepositoryAdapter {
    pool: SqlitePool,
}

impl RepositoryPort for RepositoryAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In repository adapter!");
    }
}
