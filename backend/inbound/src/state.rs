use application::{
    FileSystemPort, MetadataProviderPort, RepositoryPort, use_cases::dummy::DummyUseCase,
};
use axum::extract::State;
use outbound::{
    fs::FileSystemAdapter, metadata::MetadataProviderAdapter, repository::RepositoryAdapter,
};
use std::sync::Arc;

/// The server's state that handles all HTTP requests.
struct AppState<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> {
    dummy_usecase: DummyUseCase<F, R, M>,
}

impl<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> AppState<F, R, M> {
    fn new(file_system: F, repository: R, metadata_provider: M) -> Self {
        let dummy_usecase = DummyUseCase::new(file_system, repository, metadata_provider);

        Self { dummy_usecase }
    }
}
