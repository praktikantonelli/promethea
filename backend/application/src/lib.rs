//! `application`, the application layer of the project.

mod ports;
pub use ports::outbound::fs::FileSystemPort;
pub use ports::outbound::metadata::MetadataProviderPort;
pub use ports::outbound::repository::RepositoryPort;
