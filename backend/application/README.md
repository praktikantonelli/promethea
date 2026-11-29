# Application Layer

The `application` crate defines the boundary between pure domain model and concrete implementations of different ports. The split is deliberate, so that ports can depend on the domain model and stay (mostly) free of 3rd-party dependencies.
