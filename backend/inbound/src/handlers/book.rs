use crate::error::AppError;
use askama::Template;
use axum::response::{Html, IntoResponse};

/// A sample axum handler that returns a custom struct with a HTML template.
///
/// # Errors
/// Returns an error if rendering the template fails.
#[inline]
pub async fn book_handler() -> Result<impl IntoResponse, AppError> {
    let title = "A Memory of Light".into();
    let authors = vec![
        Author("Brandon Sanderson".to_owned()),
        Author("Robert Jordan".to_owned()),
    ];
    let page_count = 1056;
    let series = vec![SeriesAndVolume {
        title: Series("The Wheel of Time".to_owned()),
        index: 12.0,
    }];
    let book = BookItem {
        title,
        authors,
        page_count,
        series,
    };
    Ok(Html(book.render()?))
}

/// Sample templated struct returned by a GET request.
#[derive(Template)]
#[template(path = "book.html")]
struct BookItem {
    /// the book's title.
    title: String,
    /// the book's list of authors.
    authors: Vec<Author>,
    /// the book's page count.
    page_count: u16,
    /// the book's series memberships.
    series: Vec<SeriesAndVolume>,
}

/// Sample author struct.
struct Author(String);

/// Sample series and volume struct.
struct SeriesAndVolume {
    /// the series in question.
    title: Series,
    /// the book's entry.
    index: f32,
}

/// Sample series struct.
struct Series(String);
