# Application Layer

The `application` crate defines the boundary between pure domain model and concrete implementations of different ports. The split is deliberate, so that ports can depend on the domain model and stay (mostly) free of 3rd-party dependencies.

## Ports
The `ports` module defines the application's ports. Each port deals with a specific aspect of the software, and defines the operations an adapter of that part needs to define in order to satisfy the interface constraints between the use-case and the resulting part of the application.

## Use-Cases
Each use-case corresponds to an action the user may perform with the program. A use-case is a defined operation consisting of the multiple different parts of the system. For example, the user may want to add a book to their library. In that case, the use-case defines what each part of the system needs to do to achieve that. The book needs to be registered in the repository, and it has to be stored at the correct location. The use-case would therefore define which operations of the `RepositoryPort` and the `FileSystemPort` need to be executed (order, arguments, meaning of returned values, ...) for that to happen.
