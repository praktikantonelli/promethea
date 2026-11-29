/// Handler for "/greet" route with query.
#[derive(Debug, Deserialize)]
struct GreetingHandlerQuery {
    /// name, supplied via input field.
    name: String,
}

/// The axum handler for the greet request.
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
