/// The contract required of a book repository.
pub trait RepositoryPort {
    /// Some dummy method for demonstration purposes.
    fn some_method(&self);
}

/// Errors dealing with the repository.
#[derive(Debug, thiserror::Error)]
pub enum RepositoryError {
    /// could not create connection pool.
    #[error("Failed to create connection pool: `{message}`")]
    PoolCreation {
        /// the reason why pool creation failed.
        message: String,
    },
    /// could not run migrations.
    #[error("Failed to migrate: `{message}`")]
    Migration {
        /// the reason why migrations failed to apply.
        message: String,
    },
}
