-- Calibre-Web Automated: schema-only reference
-- Source: https://github.com/crocodilestick/Calibre-Web-Automated/tree/5c160e395d5a93a1b56b71c9b8793a03e48bc779
-- Snapshot: 2026-12-16, repository default branch at 5c160e395d5a93a1b56b71c9b8793a03e48bc779
-- SQLite; GPL-3.0. Reconstructed fresh-install DDL from SQLAlchemy model declarations (Python-side defaults intentionally excluded). Separate databases: execute each DATABASE section independently. Runtime feature flags determine optional tables. Schema of pre-existing installations can differ.
-- No application data or credentials. Not an application installer.

-- =============================================================================
-- DATABASE: app.db
-- SOURCE: cps/ub.py; cps/config_sql.py; cps/progress_syncing/models.py
-- =============================================================================
CREATE TABLE "user" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "name" VARCHAR(64) UNIQUE,
    "email" VARCHAR(120) UNIQUE,
    "role" SMALLINT,
    "password" VARCHAR,
    "kindle_mail" VARCHAR(120),
    "kindle_mail_subject" VARCHAR(256),
    "locale" VARCHAR(2),
    "sidebar_view" INTEGER,
    "default_language" VARCHAR(3),
    "denied_tags" VARCHAR,
    "allowed_tags" VARCHAR,
    "denied_column_value" VARCHAR,
    "allowed_column_value" VARCHAR,
    "view_settings" JSON,
    "kobo_only_shelves_sync" INTEGER,
    "opds_only_shelves_sync" INTEGER,
    "hardcover_token" VARCHAR UNIQUE,
    "theme" INTEGER,
    "auto_send_enabled" BOOLEAN,
    "allow_additional_ereader_emails" BOOLEAN
);


CREATE TABLE "oauthProvider" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "provider_name" VARCHAR,
    "oauth_client_id" VARCHAR,
    "oauth_client_secret" VARCHAR,
    "oauth_base_url" VARCHAR,
    "oauth_authorize_url" VARCHAR,
    "oauth_token_url" VARCHAR,
    "oauth_userinfo_url" VARCHAR,
    "oauth_admin_group" VARCHAR,
    "metadata_url" VARCHAR,
    "scope" VARCHAR,
    "username_mapper" VARCHAR,
    "email_mapper" VARCHAR,
    "login_button" VARCHAR,
    "active" BOOLEAN
);


CREATE TABLE "user_session" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER REFERENCES "user"("id"),
    "session_key" VARCHAR,
    "random" VARCHAR,
    "expiry" INTEGER
);


CREATE TABLE "shelf" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "uuid" VARCHAR,
    "name" VARCHAR,
    "is_public" INTEGER,
    "user_id" INTEGER REFERENCES "user"("id"),
    "kobo_sync" BOOLEAN,
    "created" DATETIME,
    "last_modified" DATETIME
);


CREATE TABLE "magic_shelf" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "uuid" VARCHAR,
    "name" VARCHAR,
    "is_public" INTEGER,
    "is_system" BOOLEAN,
    "user_id" INTEGER REFERENCES "user"("id"),
    "icon" VARCHAR,
    "rules" JSON,
    "kobo_sync" BOOLEAN,
    "created" DATETIME,
    "last_modified" DATETIME,
    CONSTRAINT "unique_user_system_shelf_name" UNIQUE ("user_id", "name", "is_system")
);


CREATE TABLE "magic_shelf_cache" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "shelf_id" INTEGER REFERENCES "magic_shelf"("id"),
    "user_id" INTEGER REFERENCES "user"("id"),
    "sort_param" VARCHAR,
    "book_ids" JSON,
    "total_count" INTEGER,
    "created_at" DATETIME
);
CREATE INDEX "ix_magic_shelf_cache_shelf_id" ON "magic_shelf_cache" ("shelf_id");
CREATE INDEX "ix_magic_shelf_cache_user_id" ON "magic_shelf_cache" ("user_id");
CREATE INDEX "ix_magic_shelf_cache_lookup" ON "magic_shelf_cache" ("shelf_id", "user_id", "sort_param");

CREATE TABLE "opds_shelf_exposure" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER NOT NULL REFERENCES "user"("id"),
    "shelf_id" INTEGER NOT NULL REFERENCES "shelf"("id"),
    CONSTRAINT "unique_user_opds_shelf_exposure" UNIQUE ("user_id", "shelf_id")
);
CREATE INDEX "ix_opds_shelf_exposure_user_id" ON "opds_shelf_exposure" ("user_id");
CREATE INDEX "ix_opds_shelf_exposure_shelf_id" ON "opds_shelf_exposure" ("shelf_id");

CREATE TABLE "opds_magic_shelf_exposure" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER NOT NULL REFERENCES "user"("id"),
    "shelf_id" INTEGER NOT NULL REFERENCES "magic_shelf"("id"),
    CONSTRAINT "unique_user_opds_magic_shelf_exposure" UNIQUE ("user_id", "shelf_id")
);
CREATE INDEX "ix_opds_magic_shelf_exposure_user_id" ON "opds_magic_shelf_exposure" ("user_id");
CREATE INDEX "ix_opds_magic_shelf_exposure_shelf_id" ON "opds_magic_shelf_exposure" ("shelf_id");

CREATE TABLE "hidden_magic_shelf_templates" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER NOT NULL REFERENCES "user"("id"),
    "template_key" VARCHAR,
    "shelf_id" INTEGER REFERENCES "magic_shelf"("id"),
    "hidden_at" DATETIME,
    CONSTRAINT "unique_user_template_hidden" UNIQUE ("user_id", "template_key"),
    CONSTRAINT "unique_user_shelf_hidden" UNIQUE ("user_id", "shelf_id")
);


CREATE TABLE "dismissed_duplicate_groups" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER NOT NULL REFERENCES "user"("id"),
    "group_hash" VARCHAR(32) NOT NULL,
    "dismissed_at" DATETIME,
    CONSTRAINT "unique_user_duplicate_dismissed" UNIQUE ("user_id", "group_hash")
);


CREATE TABLE "book_shelf_link" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "book_id" INTEGER,
    "order" INTEGER,
    "shelf" INTEGER REFERENCES "shelf"("id"),
    "date_added" DATETIME
);


CREATE TABLE "shelf_archive" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "uuid" VARCHAR,
    "user_id" INTEGER REFERENCES "user"("id"),
    "last_modified" DATETIME
);


CREATE TABLE "book_read_link" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "book_id" INTEGER,
    "user_id" INTEGER REFERENCES "user"("id"),
    "read_status" INTEGER NOT NULL,
    "last_modified" DATETIME,
    "last_time_started_reading" DATETIME,
    "times_started_reading" INTEGER NOT NULL
);


CREATE TABLE "bookmark" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER REFERENCES "user"("id"),
    "book_id" INTEGER,
    "format" VARCHAR COLLATE "NOCASE",
    "bookmark_key" VARCHAR
);


CREATE TABLE "archived_book" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER REFERENCES "user"("id"),
    "book_id" INTEGER,
    "is_archived" BOOLEAN,
    "last_modified" DATETIME
);


CREATE TABLE "kobo_synced_books" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER REFERENCES "user"("id"),
    "book_id" INTEGER
);


CREATE TABLE "kobo_reading_state" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER REFERENCES "user"("id"),
    "book_id" INTEGER,
    "last_modified" DATETIME,
    "priority_timestamp" DATETIME
);


CREATE TABLE "kobo_bookmark" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "kobo_reading_state_id" INTEGER REFERENCES "kobo_reading_state"("id"),
    "last_modified" DATETIME,
    "location_source" VARCHAR,
    "location_type" VARCHAR,
    "location_value" VARCHAR,
    "progress_percent" FLOAT,
    "content_source_progress_percent" FLOAT
);


CREATE TABLE "kobo_statistics" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "kobo_reading_state_id" INTEGER REFERENCES "kobo_reading_state"("id"),
    "last_modified" DATETIME,
    "remaining_time_minutes" INTEGER,
    "spent_reading_minutes" INTEGER
);


CREATE TABLE "kobo_annotation_sync" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "user_id" INTEGER NOT NULL REFERENCES "user"("id"),
    "annotation_id" VARCHAR NOT NULL,
    "book_id" INTEGER NOT NULL,
    "synced_to_hardcover" BOOLEAN,
    "hardcover_journal_id" INTEGER,
    "created_at" DATETIME,
    "last_synced" DATETIME,
    "highlighted_text" VARCHAR,
    "highlight_color" VARCHAR,
    "note_text" VARCHAR
);
CREATE INDEX "ix_kobo_annotation_sync_user_annotation" ON "kobo_annotation_sync" ("user_id", "annotation_id");
CREATE INDEX "ix_kobo_annotation_sync_user_book" ON "kobo_annotation_sync" ("user_id", "book_id");

CREATE TABLE "hardcover_book_blacklist" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "book_id" INTEGER NOT NULL UNIQUE,
    "blacklist_annotations" BOOLEAN,
    "blacklist_reading_progress" BOOLEAN
);


CREATE TABLE "hardcover_match_queue" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "book_id" INTEGER NOT NULL,
    "book_title" VARCHAR NOT NULL,
    "book_authors" VARCHAR NOT NULL,
    "search_query" VARCHAR NOT NULL,
    "hardcover_results" VARCHAR NOT NULL,
    "confidence_scores" VARCHAR NOT NULL,
    "created_at" VARCHAR NOT NULL,
    "reviewed" INTEGER NOT NULL,
    "selected_result_id" VARCHAR,
    "review_action" VARCHAR,
    "reviewed_at" VARCHAR,
    "reviewed_by" VARCHAR
);


CREATE TABLE "downloads" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "book_id" INTEGER,
    "user_id" INTEGER REFERENCES "user"("id")
);


CREATE TABLE "registration" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "domain" VARCHAR,
    "allow" INTEGER
);


CREATE TABLE "remote_auth_token" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "auth_token" VARCHAR UNIQUE,
    "user_id" INTEGER REFERENCES "user"("id"),
    "verified" BOOLEAN,
    "expiration" DATETIME,
    "token_type" INTEGER
);


CREATE TABLE "thumbnail" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "entity_id" INTEGER,
    "uuid" VARCHAR UNIQUE,
    "format" VARCHAR,
    "type" SMALLINT,
    "resolution" SMALLINT,
    "filename" VARCHAR,
    "generated_at" DATETIME,
    "expiration" DATETIME
);


CREATE TABLE "flask_settings" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "flask_session_key" BLOB
);


CREATE TABLE "settings" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "mail_server" VARCHAR,
    "mail_port" INTEGER,
    "mail_use_ssl" SMALLINT,
    "mail_login" VARCHAR,
    "mail_password_e" VARCHAR,
    "mail_password" VARCHAR,
    "mail_from" VARCHAR,
    "mail_size" INTEGER,
    "mail_server_type" SMALLINT,
    "mail_gmail_token" JSON,
    "config_calibre_dir" VARCHAR,
    "config_calibre_uuid" VARCHAR,
    "config_calibre_split" BOOLEAN,
    "config_calibre_split_dir" VARCHAR,
    "config_external_port" INTEGER,
    "config_certfile" VARCHAR,
    "config_keyfile" VARCHAR,
    "config_trustedhosts" VARCHAR,
    "config_calibre_web_title" VARCHAR,
    "config_books_per_page" INTEGER,
    "config_random_books" INTEGER,
    "config_authors_max" INTEGER,
    "config_read_column" INTEGER,
    "config_title_regex" VARCHAR,
    "config_theme" INTEGER,
    "config_log_level" SMALLINT,
    "config_logfile" VARCHAR,
    "config_access_log" SMALLINT,
    "config_access_logfile" VARCHAR,
    "config_uploading" SMALLINT,
    "config_anonbrowse" SMALLINT,
    "config_public_reg" SMALLINT,
    "config_remote_login" BOOLEAN,
    "config_use_https" BOOLEAN,
    "config_kobo_sync" BOOLEAN,
    "config_kobo_sync_magic_shelves" BOOLEAN,
    "config_hardcover_sync" BOOLEAN,
    "config_hardcover_annotations_sync" BOOLEAN,
    "config_default_role" SMALLINT,
    "config_default_show" SMALLINT,
    "config_default_language" VARCHAR(3),
    "config_default_locale" VARCHAR(2),
    "config_columns_to_ignore" VARCHAR,
    "config_denied_tags" VARCHAR,
    "config_allowed_tags" VARCHAR,
    "config_restricted_column" SMALLINT,
    "config_denied_column_value" VARCHAR,
    "config_allowed_column_value" VARCHAR,
    "config_use_google_drive" BOOLEAN,
    "config_google_drive_folder" VARCHAR,
    "config_google_drive_watch_changes_response" JSON,
    "config_use_goodreads" BOOLEAN,
    "config_goodreads_api_key" VARCHAR,
    "config_hardcover_token" VARCHAR,
    "config_register_email" BOOLEAN,
    "config_login_type" INTEGER,
    "config_kobo_proxy" BOOLEAN,
    "config_ldap_provider_url" VARCHAR,
    "config_ldap_port" SMALLINT,
    "config_ldap_authentication" SMALLINT,
    "config_ldap_serv_username" VARCHAR,
    "config_ldap_serv_password_e" VARCHAR,
    "config_ldap_serv_password" VARCHAR,
    "config_ldap_encryption" SMALLINT,
    "config_ldap_cacert_path" VARCHAR,
    "config_ldap_cert_path" VARCHAR,
    "config_ldap_key_path" VARCHAR,
    "config_ldap_dn" VARCHAR,
    "config_ldap_user_object" VARCHAR,
    "config_ldap_member_user_object" VARCHAR,
    "config_ldap_openldap" BOOLEAN,
    "config_ldap_group_object_filter" VARCHAR,
    "config_ldap_group_members_field" VARCHAR,
    "config_ldap_group_name" VARCHAR,
    "config_kepubifypath" VARCHAR,
    "config_converterpath" VARCHAR,
    "config_binariesdir" VARCHAR,
    "config_calibre" VARCHAR,
    "config_rarfile_location" VARCHAR,
    "config_upload_formats" VARCHAR,
    "config_unicode_filename" BOOLEAN,
    "config_embed_metadata" BOOLEAN,
    "config_updatechannel" INTEGER,
    "config_reverse_proxy_login_header_name" VARCHAR,
    "config_allow_reverse_proxy_header_login" BOOLEAN,
    "config_reverse_proxy_auto_create_users" BOOLEAN,
    "config_ldap_auto_create_users" BOOLEAN,
    "config_oauth_redirect_host" VARCHAR,
    "config_disable_standard_login" BOOLEAN,
    "config_enable_oauth_group_admin_management" BOOLEAN,
    "schedule_start_time" INTEGER,
    "schedule_duration" INTEGER,
    "schedule_generate_book_covers" BOOLEAN,
    "schedule_generate_series_covers" BOOLEAN,
    "schedule_reconnect" BOOLEAN,
    "schedule_metadata_backup" BOOLEAN,
    "config_password_policy" BOOLEAN,
    "config_password_min_length" INTEGER,
    "config_password_number" BOOLEAN,
    "config_password_lower" BOOLEAN,
    "config_password_upper" BOOLEAN,
    "config_password_character" BOOLEAN,
    "config_password_special" BOOLEAN,
    "config_session" INTEGER,
    "config_ratelimiter" BOOLEAN,
    "config_limiter_uri" VARCHAR,
    "config_limiter_options" VARCHAR,
    "config_check_extensions" BOOLEAN
);


-- Optional Flask-Dance OAuth table: mixin attributes from CWA bundled app.db.
CREATE TABLE flask_dance_oauth (
	provider_user_id VARCHAR(256), 
	user_id INTEGER, 
	id INTEGER NOT NULL, 
	provider VARCHAR(50) NOT NULL, 
	created_at DATETIME NOT NULL, 
	token JSON NOT NULL, 
	PRIMARY KEY (id), 
	FOREIGN KEY(user_id) REFERENCES user (id)
);

-- KOReader progress extension (conditionally initialized).
CREATE TABLE kosync_progress (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    user_id INTEGER NOT NULL,
                    document TEXT NOT NULL,
                    progress TEXT NOT NULL,
                    percentage REAL NOT NULL,
                    device TEXT NOT NULL,
                    device_id TEXT,
                    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    FOREIGN KEY (user_id) REFERENCES user(id) ON DELETE CASCADE
                );
CREATE INDEX idx_kosync_user_document ON kosync_progress(user_id, document);
CREATE INDEX idx_kosync_document ON kosync_progress(document);

-- =============================================================================
-- DATABASE: gdrive.db (optional, Google Drive cache)
-- SOURCE: cps/gdriveutils.py
-- =============================================================================
CREATE TABLE "gdrive_ids" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "gdrive_id" INTEGER UNIQUE,
    "path" VARCHAR,
    CONSTRAINT "_gdrive_path_uc" UNIQUE ("gdrive_id", "path")
);


CREATE TABLE "permissions_added" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "gdrive_id" INTEGER UNIQUE
);

-- =============================================================================
-- DATABASE: metadata.db (external Calibre library; bundled empty_library/metadata.db, schema version 25 plus CWA checksum extension)
-- SOURCE: empty_library/metadata.db; cps/progress_syncing/models.py
-- =============================================================================
CREATE TABLE authors ( id   INTEGER PRIMARY KEY,
                              name TEXT NOT NULL COLLATE NOCASE,
                              sort TEXT COLLATE NOCASE,
                              link TEXT NOT NULL DEFAULT "",
                              UNIQUE(name)
                             );

CREATE TABLE books ( id      INTEGER PRIMARY KEY AUTOINCREMENT,
                             title     TEXT NOT NULL DEFAULT 'Unknown' COLLATE NOCASE,
                             sort      TEXT COLLATE NOCASE,
                             timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                             pubdate   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                             series_index REAL NOT NULL DEFAULT 1.0,
                             author_sort TEXT COLLATE NOCASE,
                             isbn TEXT DEFAULT "" COLLATE NOCASE,
                             lccn TEXT DEFAULT "" COLLATE NOCASE,
                             path TEXT NOT NULL DEFAULT "",
                             flags INTEGER NOT NULL DEFAULT 1,
                             uuid TEXT,
                             has_cover BOOL DEFAULT 0,
                             last_modified TIMESTAMP NOT NULL DEFAULT "2000-01-01 00:00:00+00:00");

CREATE TABLE books_authors_link ( id INTEGER PRIMARY KEY,
                                          book INTEGER NOT NULL,
                                          author INTEGER NOT NULL,
                                          UNIQUE(book, author)
                                        );

CREATE TABLE books_languages_link ( id INTEGER PRIMARY KEY,
                                            book INTEGER NOT NULL,
                                            lang_code INTEGER NOT NULL,
                                            item_order INTEGER NOT NULL DEFAULT 0,
                                            UNIQUE(book, lang_code)
        );

CREATE TABLE books_plugin_data(id INTEGER PRIMARY KEY,
                                     book INTEGER NOT NULL,
                                     name TEXT NOT NULL,
                                     val TEXT NOT NULL,
                                     UNIQUE(book,name));

CREATE TABLE books_publishers_link ( id INTEGER PRIMARY KEY,
                                          book INTEGER NOT NULL,
                                          publisher INTEGER NOT NULL,
                                          UNIQUE(book)
                                        );

CREATE TABLE books_ratings_link ( id INTEGER PRIMARY KEY,
                                          book INTEGER NOT NULL,
                                          rating INTEGER NOT NULL,
                                          UNIQUE(book, rating)
                                        );

CREATE TABLE books_series_link ( id INTEGER PRIMARY KEY,
                                          book INTEGER NOT NULL,
                                          series INTEGER NOT NULL,
                                          UNIQUE(book)
                                        );

CREATE TABLE books_tags_link ( id INTEGER PRIMARY KEY,
                                          book INTEGER NOT NULL,
                                          tag INTEGER NOT NULL,
                                          UNIQUE(book, tag)
                                        );

CREATE TABLE comments ( id INTEGER PRIMARY KEY,
                              book INTEGER NOT NULL,
                              text TEXT NOT NULL COLLATE NOCASE,
                              UNIQUE(book)
                            );

CREATE TABLE conversion_options ( id INTEGER PRIMARY KEY,
                                          format TEXT NOT NULL COLLATE NOCASE,
                                          book INTEGER,
                                          data BLOB NOT NULL,
                                          UNIQUE(format,book)
                                        );

CREATE TABLE custom_columns (
                    id       INTEGER PRIMARY KEY AUTOINCREMENT,
                    label    TEXT NOT NULL,
                    name     TEXT NOT NULL,
                    datatype TEXT NOT NULL,
                    mark_for_delete   BOOL DEFAULT 0 NOT NULL,
                    editable BOOL DEFAULT 1 NOT NULL,
                    display  TEXT DEFAULT "{}" NOT NULL,
                    is_multiple BOOL DEFAULT 0 NOT NULL,
                    normalized BOOL NOT NULL,
                    UNIQUE(label)
                );

CREATE TABLE data ( id     INTEGER PRIMARY KEY,
                            book   INTEGER NOT NULL,
                            format TEXT NOT NULL COLLATE NOCASE,
                            uncompressed_size INTEGER NOT NULL,
                            name TEXT NOT NULL,
                            UNIQUE(book, format)
);

CREATE TABLE feeds ( id   INTEGER PRIMARY KEY,
                              title TEXT NOT NULL,
                              script TEXT NOT NULL,
                              UNIQUE(title)
                             );

CREATE TABLE identifiers  ( id     INTEGER PRIMARY KEY,
                                    book   INTEGER NOT NULL,
                                    type   TEXT NOT NULL DEFAULT "isbn" COLLATE NOCASE,
                                    val    TEXT NOT NULL COLLATE NOCASE,
                                    UNIQUE(book, type)
        );

CREATE TABLE languages    ( id        INTEGER PRIMARY KEY,
                                    lang_code TEXT NOT NULL COLLATE NOCASE,
                                    UNIQUE(lang_code)
        );

CREATE TABLE library_id ( id   INTEGER PRIMARY KEY,
                                  uuid TEXT NOT NULL,
                                  UNIQUE(uuid)
        );

CREATE TABLE metadata_dirtied(id INTEGER PRIMARY KEY,
                             book INTEGER NOT NULL,
                             UNIQUE(book));

CREATE TABLE annotations_dirtied(id INTEGER PRIMARY KEY,
                             book INTEGER NOT NULL,
                             UNIQUE(book));

CREATE TABLE preferences(id INTEGER PRIMARY KEY,
                                 key TEXT NOT NULL,
                                 val TEXT NOT NULL,
                                 UNIQUE(key));

CREATE TABLE publishers ( id   INTEGER PRIMARY KEY,
                                  name TEXT NOT NULL COLLATE NOCASE,
                                  sort TEXT COLLATE NOCASE,
                                  UNIQUE(name)
                             );

CREATE TABLE ratings ( id   INTEGER PRIMARY KEY,
                               rating INTEGER CHECK(rating > -1 AND rating < 11),
                               UNIQUE (rating)
                             );

CREATE TABLE series ( id   INTEGER PRIMARY KEY,
                              name TEXT NOT NULL COLLATE NOCASE,
                              sort TEXT COLLATE NOCASE,
                              UNIQUE (name)
                             );

CREATE TABLE tags ( id   INTEGER PRIMARY KEY,
                            name TEXT NOT NULL COLLATE NOCASE,
                            UNIQUE (name)
                             );

CREATE TABLE last_read_positions ( id INTEGER PRIMARY KEY,
	book INTEGER NOT NULL,
	format TEXT NOT NULL COLLATE NOCASE,
	user TEXT NOT NULL,
	device TEXT NOT NULL,
	cfi TEXT NOT NULL,
	epoch REAL NOT NULL,
	pos_frac REAL NOT NULL DEFAULT 0,
	UNIQUE(user, device, book, format)
);

CREATE TABLE annotations ( id INTEGER PRIMARY KEY,
	book INTEGER NOT NULL,
	format TEXT NOT NULL COLLATE NOCASE,
	user_type TEXT NOT NULL,
	user TEXT NOT NULL,
	timestamp REAL NOT NULL,
	annot_id TEXT NOT NULL,
	annot_type TEXT NOT NULL,
	annot_data TEXT NOT NULL,
    searchable_text TEXT NOT NULL DEFAULT "",
    UNIQUE(book, user_type, user, format, annot_type, annot_id)
);

CREATE VIRTUAL TABLE annotations_fts USING fts5(searchable_text, content = 'annotations', content_rowid = 'id', tokenize = 'unicode61 remove_diacritics 2');

CREATE VIRTUAL TABLE annotations_fts_stemmed USING fts5(searchable_text, content = 'annotations', content_rowid = 'id', tokenize = 'porter unicode61 remove_diacritics 2');

CREATE VIEW meta AS
        SELECT id, title,
               (SELECT sortconcat(bal.id, name) FROM books_authors_link AS bal JOIN authors ON(author = authors.id) WHERE book = books.id) authors,
               (SELECT name FROM publishers WHERE publishers.id IN (SELECT publisher from books_publishers_link WHERE book=books.id)) publisher,
               (SELECT rating FROM ratings WHERE ratings.id IN (SELECT rating from books_ratings_link WHERE book=books.id)) rating,
               timestamp,
               (SELECT MAX(uncompressed_size) FROM data WHERE book=books.id) size,
               (SELECT concat(name) FROM tags WHERE tags.id IN (SELECT tag from books_tags_link WHERE book=books.id)) tags,
               (SELECT text FROM comments WHERE book=books.id) comments,
               (SELECT name FROM series WHERE series.id IN (SELECT series FROM books_series_link WHERE book=books.id)) series,
               series_index,
               sort,
               author_sort,
               (SELECT concat(format) FROM data WHERE data.book=books.id) formats,
               isbn,
               path,
               lccn,
               pubdate,
               flags,
               uuid
        FROM books;

CREATE VIEW tag_browser_authors AS SELECT
                    id,
                    name,
                    (SELECT COUNT(id) FROM books_authors_link WHERE author=authors.id) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_authors_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.author=authors.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0) avg_rating,
                     sort AS sort
                FROM authors;

CREATE VIEW tag_browser_filtered_authors AS SELECT
                    id,
                    name,
                    (SELECT COUNT(books_authors_link.id) FROM books_authors_link WHERE
                        author=authors.id AND books_list_filter(book)) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_authors_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.author=authors.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0 AND
                     books_list_filter(bl.book)) avg_rating,
                     sort AS sort
                FROM authors;

CREATE VIEW tag_browser_filtered_publishers AS SELECT
                    id,
                    name,
                    (SELECT COUNT(books_publishers_link.id) FROM books_publishers_link WHERE
                        publisher=publishers.id AND books_list_filter(book)) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_publishers_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.publisher=publishers.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0 AND
                     books_list_filter(bl.book)) avg_rating,
                     name AS sort
                FROM publishers;

CREATE VIEW tag_browser_filtered_ratings AS SELECT
                    id,
                    rating,
                    (SELECT COUNT(books_ratings_link.id) FROM books_ratings_link WHERE
                        rating=ratings.id AND books_list_filter(book)) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_ratings_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.rating=ratings.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0 AND
                     books_list_filter(bl.book)) avg_rating,
                     rating AS sort
                FROM ratings;

CREATE VIEW tag_browser_filtered_series AS SELECT
                    id,
                    name,
                    (SELECT COUNT(books_series_link.id) FROM books_series_link WHERE
                        series=series.id AND books_list_filter(book)) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_series_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.series=series.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0 AND
                     books_list_filter(bl.book)) avg_rating,
                     (title_sort(name)) AS sort
                FROM series;

CREATE VIEW tag_browser_filtered_tags AS SELECT
                    id,
                    name,
                    (SELECT COUNT(books_tags_link.id) FROM books_tags_link WHERE
                        tag=tags.id AND books_list_filter(book)) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_tags_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.tag=tags.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0 AND
                     books_list_filter(bl.book)) avg_rating,
                     name AS sort
                FROM tags;

CREATE VIEW tag_browser_publishers AS SELECT
                    id,
                    name,
                    (SELECT COUNT(id) FROM books_publishers_link WHERE publisher=publishers.id) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_publishers_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.publisher=publishers.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0) avg_rating,
                     name AS sort
                FROM publishers;

CREATE VIEW tag_browser_ratings AS SELECT
                    id,
                    rating,
                    (SELECT COUNT(id) FROM books_ratings_link WHERE rating=ratings.id) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_ratings_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.rating=ratings.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0) avg_rating,
                     rating AS sort
                FROM ratings;

CREATE VIEW tag_browser_series AS SELECT
                    id,
                    name,
                    (SELECT COUNT(id) FROM books_series_link WHERE series=series.id) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_series_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.series=series.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0) avg_rating,
                     (title_sort(name)) AS sort
                FROM series;

CREATE VIEW tag_browser_tags AS SELECT
                    id,
                    name,
                    (SELECT COUNT(id) FROM books_tags_link WHERE tag=tags.id) count,
                    (SELECT AVG(ratings.rating)
                     FROM books_tags_link AS tl, books_ratings_link AS bl, ratings
                     WHERE tl.tag=tags.id AND bl.book=tl.book AND
                     ratings.id = bl.rating AND ratings.rating <> 0) avg_rating,
                     name AS sort
                FROM tags;

CREATE INDEX authors_idx ON books (author_sort COLLATE NOCASE);

CREATE INDEX books_authors_link_aidx ON books_authors_link (author);

CREATE INDEX books_authors_link_bidx ON books_authors_link (book);

CREATE INDEX books_idx ON books (sort COLLATE NOCASE);

CREATE INDEX books_languages_link_aidx ON books_languages_link (lang_code);

CREATE INDEX books_languages_link_bidx ON books_languages_link (book);

CREATE INDEX books_publishers_link_aidx ON books_publishers_link (publisher);

CREATE INDEX books_publishers_link_bidx ON books_publishers_link (book);

CREATE INDEX books_ratings_link_aidx ON books_ratings_link (rating);

CREATE INDEX books_ratings_link_bidx ON books_ratings_link (book);

CREATE INDEX books_series_link_aidx ON books_series_link (series);

CREATE INDEX books_series_link_bidx ON books_series_link (book);

CREATE INDEX books_tags_link_aidx ON books_tags_link (tag);

CREATE INDEX books_tags_link_bidx ON books_tags_link (book);

CREATE INDEX comments_idx ON comments (book);

CREATE INDEX conversion_options_idx_a ON conversion_options (format COLLATE NOCASE);

CREATE INDEX conversion_options_idx_b ON conversion_options (book);

CREATE INDEX custom_columns_idx ON custom_columns (label);

CREATE INDEX data_idx ON data (book);

CREATE INDEX lrp_idx ON last_read_positions (book);

CREATE INDEX annot_idx ON annotations (book);

CREATE INDEX formats_idx ON data (format);

CREATE INDEX languages_idx ON languages (lang_code COLLATE NOCASE);

CREATE INDEX publishers_idx ON publishers (name COLLATE NOCASE);

CREATE INDEX series_idx ON series (name COLLATE NOCASE);

CREATE INDEX tags_idx ON tags (name COLLATE NOCASE);

CREATE TRIGGER annotations_fts_insert_trg AFTER INSERT ON annotations 
BEGIN
    INSERT INTO annotations_fts(rowid, searchable_text) VALUES (NEW.id, NEW.searchable_text);
    INSERT INTO annotations_fts_stemmed(rowid, searchable_text) VALUES (NEW.id, NEW.searchable_text);
END;

CREATE TRIGGER annotations_fts_delete_trg AFTER DELETE ON annotations 
BEGIN
    INSERT INTO annotations_fts(annotations_fts, rowid, searchable_text) VALUES('delete', OLD.id, OLD.searchable_text);
    INSERT INTO annotations_fts_stemmed(annotations_fts_stemmed, rowid, searchable_text) VALUES('delete', OLD.id, OLD.searchable_text);
END;

CREATE TRIGGER annotations_fts_update_trg AFTER UPDATE ON annotations 
BEGIN
    INSERT INTO annotations_fts(annotations_fts, rowid, searchable_text) VALUES('delete', OLD.id, OLD.searchable_text);
    INSERT INTO annotations_fts(rowid, searchable_text) VALUES (NEW.id, NEW.searchable_text);
    INSERT INTO annotations_fts_stemmed(annotations_fts_stemmed, rowid, searchable_text) VALUES('delete', OLD.id, OLD.searchable_text);
    INSERT INTO annotations_fts_stemmed(rowid, searchable_text) VALUES (NEW.id, NEW.searchable_text);
END;

CREATE TRIGGER books_delete_trg
            AFTER DELETE ON books
            BEGIN
                DELETE FROM books_authors_link WHERE book=OLD.id;
                DELETE FROM books_publishers_link WHERE book=OLD.id;
                DELETE FROM books_ratings_link WHERE book=OLD.id;
                DELETE FROM books_series_link WHERE book=OLD.id;
                DELETE FROM books_tags_link WHERE book=OLD.id;
                DELETE FROM books_languages_link WHERE book=OLD.id;
                DELETE FROM data WHERE book=OLD.id;
                DELETE FROM last_read_positions WHERE book=OLD.id;
                DELETE FROM annotations WHERE book=OLD.id;
                DELETE FROM comments WHERE book=OLD.id;
                DELETE FROM conversion_options WHERE book=OLD.id;
                DELETE FROM books_plugin_data WHERE book=OLD.id;
                DELETE FROM identifiers WHERE book=OLD.id;
        END;

CREATE TRIGGER books_insert_trg AFTER INSERT ON books
        BEGIN
            UPDATE books SET sort=title_sort(NEW.title),uuid=uuid4() WHERE id=NEW.id;
        END;

CREATE TRIGGER books_update_trg
            AFTER UPDATE ON books
            BEGIN
            UPDATE books SET sort=title_sort(NEW.title)
                         WHERE id=NEW.id AND OLD.title <> NEW.title;
            END;

CREATE TRIGGER fkc_comments_insert
        BEFORE INSERT ON comments
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_comments_update
        BEFORE UPDATE OF book ON comments
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_data_insert
        BEFORE INSERT ON data
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_data_update
        BEFORE UPDATE OF book ON data
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_lrp_insert
        BEFORE INSERT ON last_read_positions
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_lrp_update
        BEFORE UPDATE OF book ON last_read_positions
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_annot_insert
        BEFORE INSERT ON annotations
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_annot_update
        BEFORE UPDATE OF book ON annotations
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_delete_on_authors
        BEFORE DELETE ON authors
        BEGIN
            SELECT CASE
                WHEN (SELECT COUNT(id) FROM books_authors_link WHERE author=OLD.id) > 0
                THEN RAISE(ABORT, 'Foreign key violation: authors is still referenced')
            END;
        END;

CREATE TRIGGER fkc_delete_on_languages
        BEFORE DELETE ON languages
        BEGIN
            SELECT CASE
                WHEN (SELECT COUNT(id) FROM books_languages_link WHERE lang_code=OLD.id) > 0
                THEN RAISE(ABORT, 'Foreign key violation: language is still referenced')
            END;
        END;

CREATE TRIGGER fkc_delete_on_languages_link
        BEFORE INSERT ON books_languages_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from languages WHERE id=NEW.lang_code) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: lang_code not in languages')
          END;
        END;

CREATE TRIGGER fkc_delete_on_publishers
        BEFORE DELETE ON publishers
        BEGIN
            SELECT CASE
                WHEN (SELECT COUNT(id) FROM books_publishers_link WHERE publisher=OLD.id) > 0
                THEN RAISE(ABORT, 'Foreign key violation: publishers is still referenced')
            END;
        END;

CREATE TRIGGER fkc_delete_on_series
        BEFORE DELETE ON series
        BEGIN
            SELECT CASE
                WHEN (SELECT COUNT(id) FROM books_series_link WHERE series=OLD.id) > 0
                THEN RAISE(ABORT, 'Foreign key violation: series is still referenced')
            END;
        END;

CREATE TRIGGER fkc_delete_on_tags
        BEFORE DELETE ON tags
        BEGIN
            SELECT CASE
                WHEN (SELECT COUNT(id) FROM books_tags_link WHERE tag=OLD.id) > 0
                THEN RAISE(ABORT, 'Foreign key violation: tags is still referenced')
            END;
        END;

CREATE TRIGGER fkc_insert_books_authors_link
        BEFORE INSERT ON books_authors_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from authors WHERE id=NEW.author) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: author not in authors')
          END;
        END;

CREATE TRIGGER fkc_insert_books_publishers_link
        BEFORE INSERT ON books_publishers_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from publishers WHERE id=NEW.publisher) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: publisher not in publishers')
          END;
        END;

CREATE TRIGGER fkc_insert_books_ratings_link
        BEFORE INSERT ON books_ratings_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from ratings WHERE id=NEW.rating) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: rating not in ratings')
          END;
        END;

CREATE TRIGGER fkc_insert_books_series_link
        BEFORE INSERT ON books_series_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from series WHERE id=NEW.series) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: series not in series')
          END;
        END;

CREATE TRIGGER fkc_insert_books_tags_link
        BEFORE INSERT ON books_tags_link
        BEGIN
          SELECT CASE
              WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: book not in books')
              WHEN (SELECT id from tags WHERE id=NEW.tag) IS NULL
              THEN RAISE(ABORT, 'Foreign key violation: tag not in tags')
          END;
        END;

CREATE TRIGGER fkc_update_books_authors_link_a
        BEFORE UPDATE OF book ON books_authors_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_authors_link_b
        BEFORE UPDATE OF author ON books_authors_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from authors WHERE id=NEW.author) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: author not in authors')
            END;
        END;

CREATE TRIGGER fkc_update_books_languages_link_a
        BEFORE UPDATE OF book ON books_languages_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_languages_link_b
        BEFORE UPDATE OF lang_code ON books_languages_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from languages WHERE id=NEW.lang_code) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: lang_code not in languages')
            END;
        END;

CREATE TRIGGER fkc_update_books_publishers_link_a
        BEFORE UPDATE OF book ON books_publishers_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_publishers_link_b
        BEFORE UPDATE OF publisher ON books_publishers_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from publishers WHERE id=NEW.publisher) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: publisher not in publishers')
            END;
        END;

CREATE TRIGGER fkc_update_books_ratings_link_a
        BEFORE UPDATE OF book ON books_ratings_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_ratings_link_b
        BEFORE UPDATE OF rating ON books_ratings_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from ratings WHERE id=NEW.rating) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: rating not in ratings')
            END;
        END;

CREATE TRIGGER fkc_update_books_series_link_a
        BEFORE UPDATE OF book ON books_series_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_series_link_b
        BEFORE UPDATE OF series ON books_series_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from series WHERE id=NEW.series) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: series not in series')
            END;
        END;

CREATE TRIGGER fkc_update_books_tags_link_a
        BEFORE UPDATE OF book ON books_tags_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from books WHERE id=NEW.book) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: book not in books')
            END;
        END;

CREATE TRIGGER fkc_update_books_tags_link_b
        BEFORE UPDATE OF tag ON books_tags_link
        BEGIN
            SELECT CASE
                WHEN (SELECT id from tags WHERE id=NEW.tag) IS NULL
                THEN RAISE(ABORT, 'Foreign key violation: tag not in tags')
            END;
        END;

CREATE TRIGGER series_insert_trg
        AFTER INSERT ON series
        BEGIN
          UPDATE series SET sort=title_sort(NEW.name) WHERE id=NEW.id;
        END;

CREATE TRIGGER series_update_trg
        AFTER UPDATE ON series
        BEGIN
          UPDATE series SET sort=title_sort(NEW.name) WHERE id=NEW.id;
        END;
PRAGMA user_version=25;
PRAGMA application_id=0;

-- KOReader checksums (conditionally initialized by CWA).
CREATE TABLE book_format_checksums (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    book INTEGER NOT NULL,
                    format TEXT NOT NULL COLLATE NOCASE,
                    checksum TEXT NOT NULL,
                    version TEXT NOT NULL DEFAULT 'koreader',
                    created TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    FOREIGN KEY (book) REFERENCES books(id) ON DELETE CASCADE
                );
CREATE INDEX idx_checksum ON book_format_checksums(checksum);
CREATE INDEX idx_checksum_version ON book_format_checksums(checksum, version);
CREATE INDEX idx_book_format ON book_format_checksums(book, format);
CREATE INDEX idx_created ON book_format_checksums(created);

-- Runtime-generated custom columns (backend.py:create_custom_column):
-- Actual table names depend on numeric custom_columns.id and datatype.
-- For a normalized value (text, rating, series, enumeration):
-- CREATE TABLE custom_column_N (id INTEGER PRIMARY KEY AUTOINCREMENT, value <type> NOT NULL [COLLATE NOCASE], link TEXT NOT NULL DEFAULT '', UNIQUE(value));
-- CREATE TABLE books_custom_column_N_link (id INTEGER PRIMARY KEY AUTOINCREMENT, book INTEGER NOT NULL, value INTEGER NOT NULL, [extra REAL, for series] UNIQUE(book,value));
-- For unnormalized values (datetime, comments, int, bool, float, composite):
-- CREATE TABLE custom_column_N (id INTEGER PRIMARY KEY AUTOINCREMENT, book INTEGER, value <type> NOT NULL, UNIQUE(book));
-- <type> is TEXT for text/comments/series/composite/enumeration, INT for int/rating,
-- REAL for float, timestamp for datetime, BOOL for bool. The app generates indexes,
-- referential triggers and tag-browser views. No arbitrary custom columns instantiated.
-- Calibre registers connection-local functions and temporary triggers; those are not persistent DDL.

-- =============================================================================
-- DATABASE: cwa.db (automation state)
-- SOURCE: scripts/cwa_schema.sql
-- =============================================================================
CREATE TABLE IF NOT EXISTS cwa_enforcement(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, 
    timestamp TEXT NOT NULL,
    book_id INTEGER NOT NULL, 
    book_title TEXT NOT NULL,
    author TEXT NOT NULL, 
    file_path TEXT NOT NULL, 
    trigger_type TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS cwa_import(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    timestamp TEXT NOT NULL,
    filename TEXT NOT NULL,
    original_backed_up TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS cwa_conversions(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    timestamp TEXT NOT NULL,
    filename TEXT NOT NULL,
    original_format TEXT NOT NULL,
    original_backed_up TEXT NOT NULL,
    end_format TEXT DEFAULT "" NOT NULL
);
CREATE TABLE IF NOT EXISTS epub_fixes(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    timestamp TEXT NOT NULL,
    filename TEXT NOT NULL,
    manually_triggered TEXT NOT NULL,
    num_of_fixes_applied TEXT NOT NULL,
    original_backed_up TEXT NOT NULL,
    file_path TEXT NOT NULL,
    fixes_applied TEXT DEFAULT ""
);
CREATE TABLE IF NOT EXISTS cwa_settings(
    default_settings SMALLINT DEFAULT 1 NOT NULL,
    auto_backup_imports SMALLINT DEFAULT 1 NOT NULL,
    auto_backup_conversions SMALLINT DEFAULT 1 NOT NULL,
    auto_zip_backups SMALLINT DEFAULT 1 NOT NULL,
    cwa_update_notifications SMALLINT DEFAULT 1 NOT NULL,
    contribute_translations_notifications SMALLINT DEFAULT 1 NOT NULL,
    auto_convert SMALLINT DEFAULT 1 NOT NULL,
    auto_convert_target_format TEXT DEFAULT "epub" NOT NULL,
    auto_convert_ignored_formats TEXT DEFAULT "" NOT NULL,
    auto_ingest_ignored_formats TEXT DEFAULT "" NOT NULL,
    auto_convert_retained_formats TEXT DEFAULT "" NOT NULL,
    auto_ingest_automerge TEXT DEFAULT "new_record" NOT NULL,
    ingest_timeout_minutes INTEGER DEFAULT 15 NOT NULL,
    ingest_stale_temp_minutes INTEGER DEFAULT 120 NOT NULL,
    ingest_stale_temp_interval INTEGER DEFAULT 600 NOT NULL,
    auto_metadata_enforcement SMALLINT DEFAULT 1 NOT NULL,
    kindle_epub_fixer SMALLINT DEFAULT 1 NOT NULL,
    kindle_epub_fixer_aggressive SMALLINT DEFAULT 0 NOT NULL,
    koreader_sync_enabled SMALLINT DEFAULT 0 NOT NULL,
    auto_backup_epub_fixes SMALLINT DEFAULT 1 NOT NULL,
    archived_cleanup_enabled SMALLINT DEFAULT 1 NOT NULL,
    archived_cleanup_schedule TEXT DEFAULT 'daily' NOT NULL,
    archived_cleanup_schedule_day TEXT DEFAULT 'sunday' NOT NULL,
    archived_cleanup_schedule_hour INTEGER DEFAULT 3 NOT NULL,
    enable_mobile_blur SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_fetch_enabled SMALLINT DEFAULT 0 NOT NULL,
    auto_metadata_smart_application SMALLINT DEFAULT 0 NOT NULL,
    auto_metadata_update_title SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_authors SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_description SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_publisher SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_tags SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_series SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_rating SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_published_date SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_identifiers SMALLINT DEFAULT 1 NOT NULL,
    auto_metadata_update_cover SMALLINT DEFAULT 1 NOT NULL,
    cover_download_max_mb INTEGER DEFAULT 15 NOT NULL,
    metadata_provider_hierarchy TEXT DEFAULT '["ibdb","google","dnb"]' NOT NULL,
    metadata_providers_enabled TEXT DEFAULT '{}' NOT NULL,
    auto_send_delay_minutes INTEGER DEFAULT 5 NOT NULL,
    duplicate_detection_title SMALLINT DEFAULT 1 NOT NULL,
    duplicate_detection_author SMALLINT DEFAULT 1 NOT NULL,
    duplicate_detection_language SMALLINT DEFAULT 1 NOT NULL,
    duplicate_detection_series SMALLINT DEFAULT 0 NOT NULL,
    duplicate_detection_publisher SMALLINT DEFAULT 0 NOT NULL,
    duplicate_detection_format SMALLINT DEFAULT 0 NOT NULL,
    hardcover_auto_fetch_enabled SMALLINT DEFAULT 0 NOT NULL,
    hardcover_auto_fetch_schedule TEXT DEFAULT 'weekly' NOT NULL,
    hardcover_auto_fetch_schedule_day TEXT DEFAULT 'sunday' NOT NULL,
    hardcover_auto_fetch_schedule_hour INTEGER DEFAULT 2 NOT NULL,
    hardcover_auto_fetch_min_confidence REAL DEFAULT 0.85 NOT NULL,
    hardcover_auto_fetch_batch_size INTEGER DEFAULT 50 NOT NULL,
    hardcover_auto_fetch_rate_limit REAL DEFAULT 5.0 NOT NULL,
    -- Duplicate notification and auto-resolution settings
    duplicate_detection_enabled SMALLINT DEFAULT 1 NOT NULL,
    duplicate_notifications_enabled SMALLINT DEFAULT 1 NOT NULL,
    duplicate_auto_resolve_enabled SMALLINT DEFAULT 0 NOT NULL,
    duplicate_auto_resolve_strategy TEXT DEFAULT 'newest' NOT NULL,
    duplicate_auto_resolve_cooldown_minutes INTEGER DEFAULT 0 NOT NULL,  -- 0 = disabled, >0 = minutes between auto-resolutions
    duplicate_format_priority TEXT DEFAULT '{"EPUB":100,"KEPUB":95,"AZW3":90,"MOBI":80,"AZW":75,"PDF":60,"TXT":40,"CBZ":35,"CBR":35,"FB2":30,"DJVU":25,"HTML":20,"RTF":15,"DOC":10,"DOCX":10}' NOT NULL,
    -- Duplicate scanning performance settings
    duplicate_detection_use_sql SMALLINT DEFAULT 1 NOT NULL, -- Enable SQL prefilter for hybrid by default
    duplicate_scan_method TEXT DEFAULT 'hybrid' NOT NULL, -- Use hybrid prefilter by default
    duplicate_scan_enabled SMALLINT DEFAULT 1 NOT NULL,
    duplicate_scan_frequency TEXT DEFAULT 'after_import' NOT NULL,
    duplicate_scan_cron TEXT DEFAULT '' NOT NULL,
    duplicate_scan_hour INTEGER DEFAULT 3 NOT NULL,
    duplicate_scan_chunk_size INTEGER DEFAULT 5000 NOT NULL,
    duplicate_scan_debounce_seconds INTEGER DEFAULT 60 NOT NULL
);

-- Persisted scheduled jobs (initial focus: auto-send). Rows remain until dispatched or manually cleared.
CREATE TABLE IF NOT EXISTS cwa_scheduled_jobs(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    job_type TEXT NOT NULL,                     -- e.g., 'auto_send'
    book_id INTEGER,
    user_id INTEGER,
    username TEXT,
    title TEXT,
    scheduler_job_id TEXT DEFAULT '',           -- APScheduler job id for cancellation
    run_at_utc TEXT NOT NULL,                  -- ISO8601 UTC timestamp
    created_at_utc TEXT NOT NULL,              -- ISO8601 UTC timestamp
    state TEXT NOT NULL DEFAULT 'scheduled',   -- 'scheduled' | 'dispatched' | 'cancelled'
    last_error TEXT DEFAULT ''
);

CREATE TABLE IF NOT EXISTS cwa_user_activity (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER,
    user_name TEXT,
    event_type TEXT,
    item_id INTEGER,
    item_title TEXT,
    extra_data TEXT,
    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_activity_user ON cwa_user_activity(user_id);
CREATE INDEX IF NOT EXISTS idx_activity_event ON cwa_user_activity(event_type);
CREATE INDEX IF NOT EXISTS idx_activity_time ON cwa_user_activity(timestamp);

-- Hardcover auto-fetch match queue for manual review of ambiguous matches
CREATE TABLE IF NOT EXISTS hardcover_match_queue(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    book_id INTEGER NOT NULL,
    book_title TEXT NOT NULL,
    book_authors TEXT NOT NULL,
    search_query TEXT NOT NULL,
    hardcover_results TEXT NOT NULL,              -- JSON array of MetaRecord candidates
    confidence_scores TEXT NOT NULL,              -- JSON array of [score, reason] tuples
    created_at TEXT NOT NULL,
    reviewed INTEGER DEFAULT 0 NOT NULL,          -- 0=pending, 1=reviewed
    selected_result_id TEXT DEFAULT NULL,         -- Hardcover ID if manually selected
    review_action TEXT DEFAULT NULL,              -- 'accept', 'reject', 'skip'
    reviewed_at TEXT DEFAULT NULL,
    reviewed_by TEXT DEFAULT NULL
);
CREATE INDEX IF NOT EXISTS idx_hardcover_queue_book ON hardcover_match_queue(book_id);
CREATE INDEX IF NOT EXISTS idx_hardcover_queue_reviewed ON hardcover_match_queue(reviewed);

-- Stats for hardcover auto-fetch operations
CREATE TABLE IF NOT EXISTS hardcover_auto_fetch_stats(
    id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
    timestamp TEXT NOT NULL,
    books_processed INTEGER DEFAULT 0 NOT NULL,
    auto_matched INTEGER DEFAULT 0 NOT NULL,
    queued_for_review INTEGER DEFAULT 0 NOT NULL,
    skipped_no_results INTEGER DEFAULT 0 NOT NULL,
    errors INTEGER DEFAULT 0 NOT NULL,
    avg_confidence REAL DEFAULT 0.0 NOT NULL
);

-- Duplicate detection cache table
CREATE TABLE IF NOT EXISTS cwa_duplicate_cache (
    id INTEGER PRIMARY KEY CHECK (id = 1),  -- Singleton table, only one row
    scan_timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
    duplicate_groups_json TEXT,  -- JSON serialized duplicate groups
    total_count INTEGER DEFAULT 0,
    scan_pending INTEGER DEFAULT 1,  -- 1=needs scan, 0=cache valid
    last_scanned_book_id INTEGER DEFAULT 0,  -- Track last scanned book for incremental updates
    scan_duration_seconds REAL DEFAULT 0,  -- Performance tracking
    scan_method_used TEXT DEFAULT 'python'  -- Track which method was used: 'sql', 'python', 'hybrid'
);

-- Insert default row for cache table
-- Initial singleton row omitted (data, not schema).

-- Persisted duplicate key index for bounded duplicate-cache maintenance.
CREATE TABLE IF NOT EXISTS cwa_duplicate_book_keys (
    book_id INTEGER PRIMARY KEY,
    normalized_title TEXT NOT NULL DEFAULT '',
    normalized_author TEXT NOT NULL DEFAULT '',
    normalized_language TEXT NOT NULL DEFAULT '',
    normalized_series TEXT NOT NULL DEFAULT '',
    normalized_publisher TEXT NOT NULL DEFAULT '',
    format_signature TEXT NOT NULL DEFAULT '',
    duplicate_key TEXT NOT NULL,
    criteria_fingerprint TEXT NOT NULL,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_cwa_duplicate_book_keys_key
    ON cwa_duplicate_book_keys(criteria_fingerprint, duplicate_key);

-- Auto-resolution audit log
CREATE TABLE IF NOT EXISTS cwa_duplicate_resolutions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
    group_hash TEXT NOT NULL,
    group_title TEXT,
    group_author TEXT,
    kept_book_id INTEGER NOT NULL,
    deleted_book_ids TEXT NOT NULL,  -- JSON array of deleted IDs
    strategy TEXT NOT NULL,  -- 'newest', 'highest_quality_format', 'most_metadata', 'largest_file_size'
    trigger_type TEXT NOT NULL,  -- 'manual', 'scheduled', 'automatic'
    backed_up INTEGER DEFAULT 1,  -- 1=yes, 0=no
    user_id INTEGER,  -- NULL for automatic, admin user ID for manual
    notes TEXT
);

CREATE INDEX IF NOT EXISTS idx_duplicate_resolutions_timestamp ON cwa_duplicate_resolutions(timestamp);
CREATE INDEX IF NOT EXISTS idx_duplicate_resolutions_group_hash ON cwa_duplicate_resolutions(group_hash);
