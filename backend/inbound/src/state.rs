use application::{
    FileSystemPort, MetadataProviderPort, RepositoryPort, use_cases::dummy::DummyUseCase,
};

/// The server's state that handles all HTTP requests.
#[derive(Debug)]
pub struct AppState<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> {
    /// A sample use-case that can then be called via REST route handler.
    pub dummy_usecase: DummyUseCase<F, R, M>,
}

impl<F: FileSystemPort, R: RepositoryPort, M: MetadataProviderPort> AppState<F, R, M> {
    /// Create a new app state instance.
    #[inline]
    pub const fn new(file_system: F, repository: R, metadata_provider: M) -> Self {
        let dummy_usecase = DummyUseCase::new(file_system, repository, metadata_provider);

        Self { dummy_usecase }
    }
}
