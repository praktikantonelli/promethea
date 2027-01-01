//! `inbound`.

/// All HTTP route definitions, mapping to handlers.
pub mod routes;

/// error mapping from application to REST API.
pub mod error;

/// all handler definitions.
pub mod handlers;

/// axum server setup.
mod server;
pub use server::serve;
