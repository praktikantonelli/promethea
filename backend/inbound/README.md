# Inbound Adapters

The app only has one inbound adapter and no explicit inbound port, because that port is defined by the application use cases. 

## Web and API
For now, there are two modules for the HTTP adapter: `web` for the regular web server where handlers generally return HTML code for HTMX, and `api` where pure REST API routes will belong in the future, to be used outside of the browser (e.g., for CLI or a non-web client).
