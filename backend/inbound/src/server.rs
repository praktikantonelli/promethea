use std::{io, net::SocketAddr};
use tokio::net::TcpListener;

use crate::routes::create_router;

/// Sets up the axum server.
///
/// # Errors
/// This function may fail if the provided socket address is unavailable.
#[inline]
pub async fn serve(address: SocketAddr) -> io::Result<()> {
    let listener = TcpListener::bind(address).await?;

    axum::serve(listener, create_router()).await
}
