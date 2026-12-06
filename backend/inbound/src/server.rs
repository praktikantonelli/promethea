use std::{io, net::SocketAddr};
use tokio::net::TcpListener;

use crate::routes::create_router;

pub async fn serve(address: SocketAddr) -> io::Result<()> {
    let listener = TcpListener::bind(address).await?;

    axum::serve(listener, create_router()).await
}
