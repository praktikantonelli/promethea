# Inbound Adapters

The app only has one inbound adapter and no explicit inbound port, because that port is defined by the application use cases. 

## Content Type
The web server uses HTMX to control the frontend without an explicit state. Therefore, all routes in this crate return their data in HTML. If it ever comes to it that pure data (e.g., JSON) should be returned as well, for example to be used in a mobile client that does not use HTML for frontend, this can be achieved via HTTP headers:

An ordinary browser request contains the header `Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8`
A mobile client could then pass on the header `Accept: application/json`
This would allow the existing routes to be modified into something like

```rust
pub async fn sample_route(headers: HeaderMap) -> impl IntoResponse {
  if accepts_json(&headers) {
    // return JSON
  } else if is_htmx(&headers) {
    // return HTML fragment
  } else {
    // return full HTML page
  }
}
```

The sample also adds some logic to distinguish between a request that is issued via HTMX and therefore expects just a small HTML fragment that will replace another element on the current page, and a full HTML request (e.g., by navigating to a page directly via URL instead of HTMX).
