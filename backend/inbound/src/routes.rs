use crate::error::AppError;
use crate::handlers::book::book_handler;
use crate::handlers::greet::greeting_handler;
use crate::handlers::index::index_handler;
use axum::body::Body;
use axum::http::Request;
use axum::{Router, routing::get};
use tower_http::{services::ServeDir, trace::TraceLayer};
#[cfg(debug_assertions)]
use tower_livereload::LiveReloadLayer;

/// axum router setup function.
#[allow(
    clippy::missing_inline_in_public_items,
    reason = "axum setup function, called once"
)]
pub fn create_router() -> Router {
    let app = Router::new()
        .route("/", get(index_handler))
        .route("/get-book", get(book_handler))
        .route("/greet-me", get(greeting_handler))
        .nest_service(
            "/static",
            ServeDir::new(concat!(env!("CARGO_MANIFEST_DIR"), "/../../frontend")),
        )
        .fallback(|| async { AppError::NotFound })
        .layer(TraceLayer::new_for_http());

    #[allow(clippy::shadow_reuse, reason = "name must remain")]
    #[cfg(debug_assertions)]
    let app = app.layer(
        LiveReloadLayer::new()
            .request_predicate(|req: &Request<Body>| !req.headers().contains_key("HX-Request")),
    );
    app
}
