use application::RepositoryPort;
use tracing::info;

/// The adapter that implements the repository contract.
pub struct RepositoryAdapter {}

impl RepositoryPort for RepositoryAdapter {
    fn some_method(&self) {
        info!("In repository adapter!");
    }
}
