use application::FileSystemPort;
use tracing::info;

/// The adapter that implements the file system contract.
#[derive(Clone, Copy, Debug)]
pub struct FileSystemAdapter;

impl FileSystemPort for FileSystemAdapter {
    #[inline]
    fn some_method(&self) {
        info!("In file system adapter!");
    }
}
