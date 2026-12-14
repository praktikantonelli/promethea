use crate::error::AppError;
use crate::handlers::book::book_handler;
use crate::handlers::dummy::dummy_handler;
use crate::handlers::greet::greeting_handler;
use crate::handlers::index::index_handler;
use crate::state::AppState;
use axum::body::Body;
use axum::http::{Request, StatusCode};
use axum::{
    Router,
    routing::{get, post},
};
use outbound::fs::FileSystemAdapter;
use outbound::metadata::MetadataProviderAdapter;
use outbound::repository::RepositoryAdapter;
use std::sync::Arc;
use std::time::Duration;
use tower_http::{services::ServeDir, timeout::TimeoutLayer, trace::TraceLayer};
#[cfg(debug_assertions)]
use tower_livereload::LiveReloadLayer;

/// axum router setup function.
#[allow(
    clippy::missing_inline_in_public_items,
    reason = "axum setup function, called once"
)]
pub fn create_router() -> Router {
    let file_system = FileSystemAdapter {};
    let repository = RepositoryAdapter {};
    let metadata_provider = MetadataProviderAdapter {};

    let state = Arc::new(AppState::new(file_system, repository, metadata_provider));

    let app = Router::new()
        .route("/", get(index_handler))
        .route("/get-book", get(book_handler))
        .route("/greet-me", get(greeting_handler))
        .route("/dummy", post(dummy_handler))
        .route("/slow", get(|| tokio::time::sleep(Duration::from_secs(5))))
        .route("/forever", get(std::future::pending::<()>))
        .with_state(state)
        .nest_service(
            "/static",
            ServeDir::new(concat!(env!("CARGO_MANIFEST_DIR"), "/../../frontend")),
        )
        .fallback(|| async { AppError::NotFound })
        .layer((
            TraceLayer::new_for_http(),
            TimeoutLayer::with_status_code(StatusCode::REQUEST_TIMEOUT, Duration::from_secs(10)),
        ));

    #[allow(clippy::shadow_reuse, reason = "name must remain")]
    #[cfg(debug_assertions)]
    let app = app.layer(
        LiveReloadLayer::new()
            .request_predicate(|req: &Request<Body>| !req.headers().contains_key("HX-Request")),
    );
    app
}
