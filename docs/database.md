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

# Details

## Literary Work
- contains all information about a piece of literature that holds _regardless_ of medium (e.g., title, series, author(s), ...)
- also contains all information that does not need to be distinguished between media (e.g., page count)
- identifying column, a unique ID

## Author
- contains all information about the author (name, description, image path?, ...)
- identifying column, a unique ID

## Series
- contains all information about a book series (title, description)
- identifying column, a unique ID

## Physical Book
- contains all information about a _physical_ book

## Ebook
- contains all information about a _digital_ book

## Audiobook
- contains all information about an audiobook

## Relationships
In general, the second normal form should be satisfied: Every non-prime attribute must depend on the whole set of attributes for every candidate key. For this, every entity gets its own unique ID and will only appear in each entity table once. One-to-many or many-to-one relationships will be modeled by linking these IDs together in separate tables. For example, in order to describe a literary work with multiple authors, the literary work is added once to its table, and each author is added once to the table of authors. Then the ID of the literary work is added to a table containing just work IDs and author IDs, once for every individual author.

## Reading Progress
A table tracks the reading progress of each literary work. This progress should be _independent_ of the medium, i.e., an ebook and audiobook of the same literary work should show the same progress. Consuming one should add the same progress to the other.
The table can track
- start date
- end date

A second table tracks reading intervals. Each reading session gets added as one entry to the table. This table should track
- the literary work's ID
- the progress, possibly in percentage
- possibly the time (but not require it -> manual timing entry is tedious but necessary for physical books and offline ebook reading)

The general point of these tables is to allow some basic analytics of reading habits, speed, progress etc.

## Wishlist
The database shall support showing literary works that are not yet in the user's possession, a kind of wishlist. This should be possible both in a general fashion, on the basis of a literary work (e.g., "I want 'The Hobbit'", regardless of medium), and also in a more concrete fashion (e.g., "I want a physical copy of 'The Hobbit'").

This still needs to be worked out further. 
Determined details:
1. when a _general_ wish exists, adding the literary work in _any_ medium satisfies it and should therefore remove the entry from the general wishlist
2. when a _specific_ wish exists, adding the literary work in that exact medium satisfies it and should therefore remove the entry from the specific wishlist
3. when a _specific_ wish exists, adding the literary work in _any other_ medium does _not_ satisfy the wish and therefore leaves the entry in the specific wishlist

### Ordering Scenarios
1. A general wish exists and a specific wish is added --> replace the general wish with the specific one. 
2. A general wish exists and a general wish is added --> do nothing
3. A specific wish exists and a general wish is added --> do nothing
4. A specific wish exists and another specific with for the _same_ format is added --> do nothing
5. A specific wish exists and another specific wish for a _different_ format is added --> add a second specific wish

When a book is already in the library, only a specific wish for a format that is not yet available can be added. A general wish for that book would immediately be satisfied, as would be a specific wish for the same format.

# Open Questions

## Omnibus Support
The database shall be able to support so-called omnibus works; any kind of collection that would contain more than just one literary work, regardless of medium (physical, digital, audio). 

One possible solution would be to have the table that links a literary work with the concrete media allow a medium to appear multiple times with different literary works, e.g.,

| Literary Work| Book |
| -------- | ------- |
| 123 | 777    |
| 124 | 777     |
| 125 | 777    |

In this example, the physical book with ID `777` contains three literary works: IDs `123`, `124` and `125`.

Omnibus support will also make reading progress harder to quantify because the progress made in an omnibus would not reflect on a single literary medium. 

Options:
- For each omnibus, store markers where which book ends (timestamps for audiobooks, page numbers for physical/digital books) --> relate overall progress to individual work progress
  - needs manual entry for each omnibus, as this is not generally available metadata
- Automatically figure out boundaries based on structure
  - hard to say how difficult this is, but an ebook with multiple literary works inside may have an overall index, or each individual work may have the same repeating structure
  - for audiobooks, rely on chapter names/numbering or other metadata
