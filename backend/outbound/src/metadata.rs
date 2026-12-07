use application::MetadataProviderPort;
use tracing::info;

/// The adapter that implements the metadata provider contract.
#[derive(Debug, Clone, Copy)]
pub struct MetadataProviderAdapter;

impl MetadataProviderPort for MetadataProviderAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In metadata provider adapter!");
    }
}
