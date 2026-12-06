use application::{
    FileSystemPort, MetadataProviderPort, RepositoryPort, use_cases::dummy::DummyUseCase,
};

/// The server's state that handles all HTTP requests.
pub struct AppState<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> {
    pub dummy_usecase: DummyUseCase<F, R, M>,
}

impl<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> AppState<F, R, M> {
    pub fn new(file_system: F, repository: R, metadata_provider: M) -> Self {
        let dummy_usecase = DummyUseCase::new(file_system, repository, metadata_provider);

        Self { dummy_usecase }
    }
}
