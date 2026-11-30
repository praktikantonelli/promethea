use askama::Template;
use serde::Deserialize;

use axum::extract::Query;
use axum::response::{Html, IntoResponse};

use crate::error::AppError;
/// Handler for "/" route with query.
#[derive(Debug, Deserialize)]
pub struct IndexHandlerQuery {
    /// name, supplied via input field.
    #[serde(default)]
    name: String,
}

/// The axum handler for the root index.html.
///
/// # Errors
/// Returns an error if rendering the template fails.
#[inline]
pub async fn index_handler(
    Query(query): Query<IndexHandlerQuery>,
) -> Result<impl IntoResponse, AppError> {
    /// Template struct for askama's HTML template.
    #[derive(Debug, Template)]
    #[template(path = "index.html")]
    struct Tmpl {
        /// name parameter.
        name: String,
    }

    let template = Tmpl { name: query.name };
    Ok(Html(template.render()?))
}
