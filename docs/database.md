# Database

Investigated projects are 
- bookorbit
- calibre
- calibre-web
- calibre-web-automated
- audiobookshelf

Bookorbit uses postgresql, the other four use sqlite. 

# Engine
For now, use SQLite. Seems capable enough and is simpler to set up, both in development and production.

# Setup
Set up the database to read the URL from an environment variable, e.g., `DATABASE_URL`. Use a different URL for development and "production" once deployed.

For tests, maybe it would be possible to use the `:memory:` URL, which stores a SQLite database in RAM instead of an actual file. The content is wiped when the last connection to the pool closes.

```Rust
// regular use of dev/prod
let url = std::env::var("DATABASE_URL")?;
let pool = SqlitePool::connect(&url).await?;

// in tests
let pool = SqlitePool::connect("sqlite::memory:").await?;

```
Of course, the pool creation would be handled by the repository adapter, which will likely take the URL as an argument to its constructor.

# Schema
Roughly stick to old schema with some more tables following the same rules on normalization.

For example, `authors` table holding a unique author in each row, then a foreign key table that correlates books with authors.
