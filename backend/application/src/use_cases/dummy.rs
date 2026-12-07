use crate::{FileSystemPort, MetadataProviderPort, RepositoryPort};

/// A sample use-case that accesses all ports.
#[derive(Debug)]
pub struct DummyUseCase<F, R, M>
where
    F: FileSystemPort,
    R: RepositoryPort,
    M: MetadataProviderPort,
{
    /// The interface to the file system.
    file_system: F,
    /// The interface to the repository.
    repository: R,
    /// The interface to the metadata provider.
    metadata_provider: M,
}

impl<F, R, M> DummyUseCase<F, R, M>
where
    F: FileSystemPort,
    R: RepositoryPort,
    M: MetadataProviderPort,
{
    /// Create an instance of this use-case.
    #[inline]
    pub const fn new(file_system: F, repository: R, metadata_provider: M) -> Self {
        Self {
            file_system,
            repository,
            metadata_provider,
        }
    }

    /// Execute the use-case.
    #[inline]
    pub fn execute(&self) -> DummyOutput {
        self.file_system.some_method();
        self.repository.some_method();
        self.metadata_provider.some_method();
        DummyOutput
    }
}

/// Some dummy output.
#[derive(Debug, Clone, Copy)]
pub struct DummyOutput;
