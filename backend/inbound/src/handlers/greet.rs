use askama::Template;
use axum::extract::Query;
use axum::response::{Html, IntoResponse};
use serde::Deserialize;

use crate::error::AppError;
/// Handler for "/greet" route with query.
#[derive(Debug, Deserialize)]
pub struct GreetingHandlerQuery {
    /// name, supplied via input field.
    name: String,
}

/// The axum handler for the greet request.
///
/// # Errors
/// Returns an error if rendering the template fails.
#[inline]
pub async fn greeting_handler(
    Query(query): Query<GreetingHandlerQuery>,
) -> Result<impl IntoResponse, AppError> {
    /// Template struct for askama's HTML template.
    #[derive(Debug, Template)]
    #[template(path = "greet.html")]
    struct Tmpl {
        /// name parameter.
        name: String,
    }

    let template = Tmpl { name: query.name };
    Ok(Html(template.render()?))
}
