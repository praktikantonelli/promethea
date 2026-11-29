use crate::handlers::greet::greeting_handler;
use crate::handlers::index::index_handler;
use axum::{Router, routing::get};

pub fn router() -> Router {
    let app = Router::new()
        .route("/", get(index_handler))
        .route("/greet", get(greeting_handler));

    app
}
