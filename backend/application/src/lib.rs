//! `application`, the application layer of the project.

/// All ports (contracts) that the software must fulfill.
pub mod ports;

/// Use-cases define a single operation with defined start and stop the user can trigger.
pub mod use_cases;

// Re-exports
pub use ports::fs::FileSystemPort;
pub use ports::metadata::MetadataProviderPort;
pub use ports::repository::{RepositoryError, RepositoryPort};
