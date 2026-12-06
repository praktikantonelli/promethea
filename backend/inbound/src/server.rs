use std::{io, net::SocketAddr};
use tokio::net::TcpListener;

use crate::routes::router;

pub async fn serve(address: SocketAddr) -> io::Result<()> {
    let listener = TcpListener::bind(address).await?;

    axum::serve(listener, router()).await
}
