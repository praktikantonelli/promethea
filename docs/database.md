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
Create SQLite database in repository as dev environment?

Because this is for a web server, place the database in the default location (e.g., `/var/lib/promethea`, ...). No need for a user-configurable database location.

# Schema
Roughly stick to old schema with some more tables following the same rules on normalization.

For example, `authors` table holding a unique author in each row, then a foreign key table that correlates books with authors.
