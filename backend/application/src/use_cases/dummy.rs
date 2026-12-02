use crate::{FileSystemPort, MetadataProviderPort, RepositoryPort};
use std::sync::Arc;

/// A sample use-case that accesses all ports.
pub struct DummyUseCase {
    file_system: Arc<dyn FileSystemPort>,
    repository: Arc<dyn RepositoryPort>,
    metadata_provider: Arc<dyn MetadataProviderPort>,
}

impl DummyUseCase {
    /// Create an instance of this use-case.
    pub fn new(
        file_system: Arc<dyn FileSystemPort>,
        repository: Arc<dyn RepositoryPort>,
        metadata_provider: Arc<dyn MetadataProviderPort>,
    ) -> Self {
        Self {
            file_system,
            repository,
            metadata_provider,
        }
    }

    /// Execute the use-case.
    pub fn execute(&self) -> Result<DummyOutput, DummyError> {
        Ok(DummyOutput)
    }
}

#[derive(thiserror::Error, Debug)]
pub enum DummyError {}

pub struct DummyOutput;
