//! `application`, the application layer of the project.

/// All ports (contracts) that the software must fulfill.
pub mod ports;

// Re-exports
pub use ports::fs::FileSystemPort;
pub use ports::metadata::MetadataProviderPort;
pub use ports::repository::RepositoryPort;
