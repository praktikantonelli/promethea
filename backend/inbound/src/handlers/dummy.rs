use std::sync::Arc;

use crate::{error::AppError, state::AppState};
use application::{FileSystemPort, MetadataProviderPort, RepositoryPort};
use axum::{extract::State, response::IntoResponse};

/// A sample axum handler that uses a hexagonal architecture use-case for its logic.
pub async fn dummy_handler<F, R, M>(
    State(state): State<Arc<AppState<F, R, M>>>,
) -> impl IntoResponse
where
    F: FileSystemPort + Sync,
    R: RepositoryPort + Sync,
    M: MetadataProviderPort + Sync,
{
    state.dummy_usecase.execute();
}
