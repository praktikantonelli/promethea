//! `inbound`.

/// All HTTP route definitions, mapping to handlers.
pub mod routes;

/// axum state management.
pub mod state;

/// error mapping from application to REST API.
pub mod error;

/// all handler definitions.
pub mod handlers;

/// axum server setup.
mod server;
pub use server::serve;

/// server config.
mod config;
