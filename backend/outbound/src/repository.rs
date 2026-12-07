use application::RepositoryPort;
use tracing::info;

/// The adapter that implements the repository contract.
#[derive(Clone, Copy, Debug)]
pub struct RepositoryAdapter;

impl RepositoryPort for RepositoryAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In repository adapter!");
    }
}
