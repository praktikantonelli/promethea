use askama::Template;
use axum::http::StatusCode;
use axum::response::{Html, IntoResponse, Response};

/// An error type returnable by an axum handler.
#[derive(Debug, thiserror::Error)]
pub enum AppError {
    /// not found.
    #[error("Route handler not found!")]
    NotFound,
    /// could not render template.
    #[error("Failed to render HTML!")]
    Render(#[from] askama::Error),
    /// command failed.
    #[error("Failed to execute command")]
    Command,
}

impl IntoResponse for AppError {
    #[inline]
    fn into_response(self) -> Response {
        #[derive(Debug, Template)]
        #[template(path = "error.html")]
        struct Tmpl {
            /// the custom error type.
            err: AppError,
        }

        let status = match self {
            Self::NotFound => StatusCode::NOT_FOUND,
            Self::Render(_) => StatusCode::INTERNAL_SERVER_ERROR,
            Self::Command => StatusCode::INTERNAL_SERVER_ERROR,
        };
        let tmpl = Tmpl { err: self };
        tmpl.render().map_or_else(
            |_| (status, "Something went wrong").into_response(),
            |body| (status, Html(body)).into_response(),
        )
    }
}
