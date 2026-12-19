-- BookOrbit: schema-only reference
-- Source: https://github.com/bookorbit/bookorbit/tree/75a76eddf76d10974f3c27a4b6c6c90a8c495801
-- Snapshot: 2026-12-16, repository default branch at 75a76eddf76d10974f3c27a4b6c6c90a8c495801
-- PostgreSQL 18; AGPL-3.0-only and BookOrbit additional terms. Final Drizzle snapshot 0184; 198 application tables, 6 enum types, 463 explicit indexes. Runtime extensions included. Migration history and seed rows omitted.
-- No application data or credentials. Not an application installer.
-- Sources: server/src/db/migrations/meta/0184_snapshot.json; server/src/scripts/postgres-extensions.ts
SET search_path TO public;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
    CREATE EXTENSION IF NOT EXISTS "pg_trgm";
    CREATE EXTENSION IF NOT EXISTS "unaccent";
    CREATE EXTENSION IF NOT EXISTS "vector";

    CREATE OR REPLACE FUNCTION public.bookorbit_unaccent(value text)
    RETURNS text
    LANGUAGE sql
    IMMUTABLE
    PARALLEL SAFE
    STRICT
    AS $function$ SELECT public.unaccent('public.unaccent', value) $function$;

CREATE TYPE "public"."content_filter_type" AS ENUM ('include', 'exclude');
CREATE TYPE "public"."library_access_level" AS ENUM ('viewer', 'editor', 'owner');
CREATE TYPE "public"."reading_insights_sharing_level" AS ENUM ('private', 'summary', 'detailed');
CREATE TYPE "public"."user_avatar_source" AS ENUM ('none', 'external', 'uploaded');
CREATE TYPE "public"."opds_sort_order" AS ENUM ('recent', 'title_asc', 'title_desc', 'author_asc', 'author_desc', 'series_asc', 'series_desc');
CREATE TYPE "public"."book_request_media_kind" AS ENUM ('ebook', 'audiobook', 'comic');

CREATE TABLE "api_key_libraries" (
    "api_key_id" integer NOT NULL,
    "library_id" integer NOT NULL,
    CONSTRAINT "api_key_libraries_api_key_id_library_id_pk" PRIMARY KEY ("api_key_id", "library_id")
);

CREATE TABLE "api_keys" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "created_by" integer,
    "name" varchar(100) NOT NULL,
    "token_hash" varchar(64) NOT NULL,
    "token_hint" varchar(8) NOT NULL,
    "audience" varchar(20) DEFAULT 'api' NOT NULL,
    "access" varchar(10) DEFAULT 'read' NOT NULL,
    "permissions" text[] DEFAULT '{}'::text[] NOT NULL,
    "admin" boolean DEFAULT false NOT NULL,
    "library_limited" boolean DEFAULT false NOT NULL,
    "expires_at" timestamp with time zone,
    "last_used_at" timestamp with time zone,
    "last_used_ip" varchar(45),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "revoked_at" timestamp with time zone,
    CONSTRAINT "api_keys_token_hash_unique" UNIQUE ("token_hash"),
    CONSTRAINT "api_keys_audience_chk" CHECK ("api_keys"."audience" in ('api', 'opds', 'koreader')),
    CONSTRAINT "api_keys_access_chk" CHECK ("api_keys"."access" in ('read', 'write')),
    CONSTRAINT "api_keys_admin_not_library_limited_chk" CHECK (not ("api_keys"."admin" and "api_keys"."library_limited")),
    CONSTRAINT "api_keys_expires_after_created_chk" CHECK ("api_keys"."expires_at" is null or "api_keys"."expires_at" > "api_keys"."created_at")
);

CREATE TABLE "bulk_runs" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "kind" varchar(40) NOT NULL,
    "requested_by" integer,
    "credential_kind" varchar(10) NOT NULL,
    "api_key_id" integer,
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "subject_ids" integer[] DEFAULT '{}'::integer[] NOT NULL,
    "options" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "total" integer DEFAULT 0 NOT NULL,
    "processed" integer DEFAULT 0 NOT NULL,
    "succeeded" integer DEFAULT 0 NOT NULL,
    "failed" integer DEFAULT 0 NOT NULL,
    "skipped" integer DEFAULT 0 NOT NULL,
    "stats" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "failures" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "error_code" varchar(50),
    "error" text,
    "cancel_requested" boolean DEFAULT false NOT NULL,
    "actor_username" varchar(255),
    "actor_ip" varchar(64),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "started_at" timestamp with time zone,
    "finished_at" timestamp with time zone,
    "dismissed_at" timestamp with time zone,
    CONSTRAINT "bulk_runs_kind_chk" CHECK ("bulk_runs"."kind" in ('book-refresh-metadata', 'book-re-extract-cover', 'book-embed-audio-cover', 'author-refresh-metadata', 'book-move', 'book-read-aloud', 'book-story-guide')),
    CONSTRAINT "bulk_runs_status_chk" CHECK ("bulk_runs"."status" in ('queued', 'running', 'completed', 'failed', 'cancelled', 'interrupted')),
    CONSTRAINT "bulk_runs_credential_kind_chk" CHECK ("bulk_runs"."credential_kind" in ('session', 'api_key')),
    CONSTRAINT "bulk_runs_counts_nonnegative_chk" CHECK ("bulk_runs"."total" >= 0 and "bulk_runs"."processed" >= 0 and "bulk_runs"."succeeded" >= 0 and "bulk_runs"."failed" >= 0 and "bulk_runs"."skipped" >= 0)
);

CREATE TABLE "audit_log" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "user_id" integer,
    "actor_username" varchar(255) NOT NULL,
    "action" varchar(100) NOT NULL,
    "resource" varchar(100),
    "resource_id" integer,
    "resource_label" varchar(255),
    "description" text NOT NULL,
    "ip" varchar(45),
    "meta" jsonb,
    "api_key_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "app_settings" (
    "id" serial PRIMARY KEY NOT NULL,
    "key" varchar(100) NOT NULL,
    "value" text NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "app_settings_key_unique" UNIQUE ("key")
);

CREATE TABLE "auth_sessions" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "token_version" integer NOT NULL,
    "authentication_method" varchar(20) NOT NULL,
    "client_kind" varchar(10) DEFAULT 'web' NOT NULL,
    "device_label" varchar(100),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "revoked_at" timestamp with time zone,
    CONSTRAINT "auth_sessions_client_kind_chk" CHECK ("auth_sessions"."client_kind" in ('web', 'native')),
    CONSTRAINT "auth_sessions_authentication_method_chk" CHECK ("auth_sessions"."authentication_method" in ('password', 'oidc', 'magic_link', 'setup', 'legacy'))
);

CREATE TABLE "magic_access_tokens" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "created_by" integer,
    "label" varchar(100) NOT NULL,
    "token_hash" varchar(255) NOT NULL,
    "raw_token" varchar(255) NOT NULL,
    "is_active" boolean DEFAULT true NOT NULL,
    "expires_at" timestamp with time zone,
    "last_used_at" timestamp with time zone,
    "use_count" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "revoked_at" timestamp with time zone,
    CONSTRAINT "magic_access_tokens_token_hash_unique" UNIQUE ("token_hash"),
    CONSTRAINT "magic_access_tokens_use_count_nonneg_chk" CHECK ("magic_access_tokens"."use_count" >= 0)
);

CREATE TABLE "password_reset_tokens" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "token_hash" varchar(255) NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "used_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "password_reset_tokens_token_hash_unique" UNIQUE ("token_hash"),
    CONSTRAINT "password_reset_tokens_expires_after_created_chk" CHECK ("password_reset_tokens"."expires_at" > "password_reset_tokens"."created_at")
);

CREATE TABLE "refresh_tokens" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "session_id" integer,
    "token_hash" varchar(255) NOT NULL,
    "authentication_method" varchar(20) DEFAULT 'legacy' NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "revoked_at" timestamp with time zone,
    "rotated_at" timestamp with time zone,
    "replaced_by_token_hash" varchar(64),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "refresh_tokens_token_hash_unique" UNIQUE ("token_hash"),
    CONSTRAINT "refresh_tokens_expires_after_created_chk" CHECK ("refresh_tokens"."expires_at" > "refresh_tokens"."created_at"),
    CONSTRAINT "refresh_tokens_authentication_method_chk" CHECK ("refresh_tokens"."authentication_method" in ('password', 'oidc', 'magic_link', 'setup', 'legacy'))
);

CREATE TABLE "user_content_filter_genres" (
    "user_id" integer NOT NULL,
    "filter_type" "public"."content_filter_type" NOT NULL,
    "genre_id" integer NOT NULL,
    CONSTRAINT "user_content_filter_genres_user_id_filter_type_genre_id_pk" PRIMARY KEY ("user_id", "filter_type", "genre_id")
);

CREATE TABLE "user_content_filter_tags" (
    "user_id" integer NOT NULL,
    "filter_type" "public"."content_filter_type" NOT NULL,
    "tag_id" integer NOT NULL,
    CONSTRAINT "user_content_filter_tags_user_id_filter_type_tag_id_pk" PRIMARY KEY ("user_id", "filter_type", "tag_id")
);

CREATE TABLE "user_library_access" (
    "user_id" integer NOT NULL,
    "library_id" integer NOT NULL,
    "access_level" "public"."library_access_level" DEFAULT 'viewer' NOT NULL,
    CONSTRAINT "user_library_access_user_id_library_id_pk" PRIMARY KEY ("user_id", "library_id")
);

CREATE TABLE "user_permissions" (
    "user_id" integer NOT NULL,
    "permission_name" varchar(100) NOT NULL,
    CONSTRAINT "user_permissions_user_id_permission_name_pk" PRIMARY KEY ("user_id", "permission_name")
);

CREATE TABLE "users" (
    "id" serial PRIMARY KEY NOT NULL,
    "username" varchar(100) NOT NULL,
    "name" varchar(255) NOT NULL,
    "email" varchar(255),
    "password_hash" varchar(255) NOT NULL,
    "active" boolean DEFAULT true NOT NULL,
    "is_superuser" boolean DEFAULT false NOT NULL,
    "is_default_password" boolean DEFAULT false NOT NULL,
    "token_version" integer DEFAULT 1 NOT NULL,
    "failed_login_attempts" integer DEFAULT 0 NOT NULL,
    "locked_until" timestamp with time zone,
    "settings" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "oidc_subject" text,
    "oidc_issuer" text,
    "avatar_url" text,
    "avatar_source" "public"."user_avatar_source" DEFAULT 'none' NOT NULL,
    "avatar_version" integer DEFAULT 0 NOT NULL,
    "provisioning_method" varchar(20) DEFAULT 'local' NOT NULL,
    "last_login_at" timestamp with time zone,
    "last_authenticated_at" timestamp with time zone,
    "see_own_requested_books" boolean DEFAULT false NOT NULL,
    "reading_insights_sharing_level" "public"."reading_insights_sharing_level" DEFAULT 'private' NOT NULL,
    "reading_insights_consented_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "users_username_unique" UNIQUE ("username"),
    CONSTRAINT "users_email_unique" UNIQUE ("email"),
    CONSTRAINT "users_provisioning_method_chk" CHECK ("users"."provisioning_method" in ('local', 'manual', 'oidc', 'shared')),
    CONSTRAINT "users_token_version_nonnegative_chk" CHECK ("users"."token_version" >= 0),
    CONSTRAINT "users_failed_login_attempts_nonnegative_chk" CHECK ("users"."failed_login_attempts" >= 0),
    CONSTRAINT "users_avatar_version_nonnegative_chk" CHECK ("users"."avatar_version" >= 0),
    CONSTRAINT "users_reading_insights_consent_chk" CHECK (("users"."reading_insights_sharing_level" = 'private' and "users"."reading_insights_consented_at" is null) or ("users"."reading_insights_sharing_level" <> 'private' and "users"."reading_insights_consented_at" is not null))
);

CREATE TABLE "comic_metadata" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_id" integer NOT NULL,
    "issue_number" text,
    "volume_name" text,
    "pencillers" text[],
    "inkers" text[],
    "colorists" text[],
    "letterers" text[],
    "cover_artists" text[],
    "characters" text[],
    "teams" text[],
    "locations" text[],
    "story_arcs" text[],
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "comic_metadata_book_id_unique" UNIQUE ("book_id")
);

CREATE TABLE "book_custom_metadata_values" (
    "book_id" integer NOT NULL,
    "field_id" integer NOT NULL,
    "value_text" text,
    "value_number" double precision,
    "value_date" date,
    "value_boolean" boolean,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_custom_metadata_values_book_id_field_id_pk" PRIMARY KEY ("book_id", "field_id"),
    CONSTRAINT "book_custom_metadata_values_single_value_chk" CHECK ((
        ("book_custom_metadata_values"."value_text" is not null)::int +
        ("book_custom_metadata_values"."value_number" is not null)::int +
        ("book_custom_metadata_values"."value_date" is not null)::int +
        ("book_custom_metadata_values"."value_boolean" is not null)::int
      ) <= 1)
);

CREATE TABLE "custom_metadata_fields" (
    "id" serial PRIMARY KEY NOT NULL,
    "key" varchar(100) NOT NULL,
    "label" varchar(255) NOT NULL,
    "type" varchar(20) NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "archived_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "custom_metadata_fields_type_chk" CHECK ("custom_metadata_fields"."type" in ('text', 'url', 'number', 'date', 'boolean')),
    CONSTRAINT "custom_metadata_fields_key_format_chk" CHECK ("custom_metadata_fields"."key" ~ '^[a-z0-9][a-z0-9_]{0,99}$'),
    CONSTRAINT "custom_metadata_fields_label_not_blank_chk" CHECK (length(btrim("custom_metadata_fields"."label")) > 0),
    CONSTRAINT "custom_metadata_fields_display_order_nonnegative_chk" CHECK ("custom_metadata_fields"."display_order" >= 0)
);

CREATE TABLE "custom_metadata_library_fields" (
    "field_id" integer NOT NULL,
    "library_id" integer NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "custom_metadata_library_fields_library_id_field_id_pk" PRIMARY KEY ("library_id", "field_id"),
    CONSTRAINT "custom_metadata_library_fields_display_order_nonnegative_chk" CHECK ("custom_metadata_library_fields"."display_order" >= 0)
);

CREATE TABLE "custom_icons" (
    "id" serial PRIMARY KEY NOT NULL,
    "slug" varchar(80) NOT NULL,
    "name" varchar(120) NOT NULL,
    "original_file_name" varchar(255) NOT NULL,
    "stored_file_name" varchar(255) NOT NULL,
    "file_size" integer NOT NULL,
    "file_hash" varchar(64) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "custom_icons_slug_chk" CHECK ("custom_icons"."slug" ~ '^[a-z0-9][a-z0-9-]*[a-z0-9]$' or "custom_icons"."slug" ~ '^[a-z0-9]$'),
    CONSTRAINT "custom_icons_file_size_positive_chk" CHECK ("custom_icons"."file_size" > 0)
);

CREATE TABLE "migration_plan_artifacts" (
    "id" serial PRIMARY KEY NOT NULL,
    "source_id" integer NOT NULL,
    "profile_id" integer NOT NULL,
    "source_snapshot_hash" varchar(128) NOT NULL,
    "profile_hash" varchar(128) NOT NULL,
    "plan_hash" varchar(128) NOT NULL,
    "plan" jsonb NOT NULL,
    "source_data" jsonb,
    "summary" jsonb NOT NULL,
    "created_by_user_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "migration_plan_artifacts_id_source_profile_unique" UNIQUE ("id", "source_id", "profile_id")
);

CREATE TABLE "migration_profiles" (
    "id" serial PRIMARY KEY NOT NULL,
    "source_id" integer NOT NULL,
    "name" varchar(255) NOT NULL,
    "version" integer DEFAULT 1 NOT NULL,
    "user_mappings" jsonb NOT NULL,
    "path_mappings" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "scope" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "created_by_user_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "migration_profiles_id_source_id_unique" UNIQUE ("id", "source_id"),
    CONSTRAINT "migration_profiles_version_positive_chk" CHECK ("migration_profiles"."version" >= 1)
);

CREATE TABLE "migration_run_metrics" (
    "id" serial PRIMARY KEY NOT NULL,
    "run_id" integer NOT NULL,
    "stage" varchar(64) NOT NULL,
    "entity_type" varchar(64) NOT NULL,
    "processed" integer DEFAULT 0 NOT NULL,
    "imported" integer DEFAULT 0 NOT NULL,
    "skipped" integer DEFAULT 0 NOT NULL,
    "unresolved" integer DEFAULT 0 NOT NULL,
    "failed" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "migration_run_metrics_processed_nonnegative_chk" CHECK ("migration_run_metrics"."processed" >= 0),
    CONSTRAINT "migration_run_metrics_imported_nonnegative_chk" CHECK ("migration_run_metrics"."imported" >= 0),
    CONSTRAINT "migration_run_metrics_skipped_nonnegative_chk" CHECK ("migration_run_metrics"."skipped" >= 0),
    CONSTRAINT "migration_run_metrics_unresolved_nonnegative_chk" CHECK ("migration_run_metrics"."unresolved" >= 0),
    CONSTRAINT "migration_run_metrics_failed_nonnegative_chk" CHECK ("migration_run_metrics"."failed" >= 0)
);

CREATE TABLE "migration_runs" (
    "id" serial PRIMARY KEY NOT NULL,
    "source_id" integer NOT NULL,
    "profile_id" integer NOT NULL,
    "plan_artifact_id" integer,
    "target_key" varchar(100) DEFAULT 'bookorbit' NOT NULL,
    "state" varchar(32) DEFAULT 'draft' NOT NULL,
    "current_stage" varchar(64),
    "triggered_by_user_id" integer,
    "started_at" timestamp with time zone,
    "ended_at" timestamp with time zone,
    "error_message" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "migration_runs_state_chk" CHECK ("state" IN ('draft', 'preflight_failed', 'dry_run_ready', 'running', 'failed', 'completed')),
    CONSTRAINT "migration_runs_started_before_ended_chk" CHECK ("migration_runs"."ended_at" is null or "migration_runs"."started_at" is null or "migration_runs"."ended_at" >= "migration_runs"."started_at")
);

CREATE TABLE "migration_sources" (
    "id" serial PRIMARY KEY NOT NULL,
    "type" varchar(50) NOT NULL,
    "name" varchar(255) NOT NULL,
    "connection_config" jsonb NOT NULL,
    "capabilities" jsonb,
    "last_validated_at" timestamp with time zone,
    "created_by_user_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "libraries" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(255) NOT NULL,
    "icon" varchar(100),
    "display_order" integer DEFAULT 0 NOT NULL,
    "cover_aspect_ratio" varchar(10) DEFAULT '2/3' NOT NULL,
    "watch" boolean DEFAULT false NOT NULL,
    "auto_scan_cron_expression" text,
    "metadata_precedence" jsonb DEFAULT '["folderStructure","embedded","nfoFile","opfFile","sidecar"]'::jsonb NOT NULL,
    "regex_metadata" jsonb,
    "format_priority" jsonb DEFAULT '["epub","pdf","cbz","cbr","cb7","mobi","azw3","azw","fb2","m4b","mp3","m4a","opus","ogg","flac"]'::jsonb NOT NULL,
    "allowed_formats" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "organization_mode" varchar(20) DEFAULT 'book_per_folder' NOT NULL,
    "added_at_source" varchar(20) DEFAULT 'imported' NOT NULL,
    "exclude_patterns" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "reading_threshold" double precision DEFAULT 0.25 NOT NULL,
    "mark_as_finished_percent_complete" double precision DEFAULT 98 NOT NULL,
    "read_only" boolean DEFAULT false NOT NULL,
    "file_write_enabled" boolean DEFAULT false NOT NULL,
    "file_write_write_cover" boolean DEFAULT true NOT NULL,
    "file_write_epub_enabled" boolean DEFAULT true NOT NULL,
    "file_write_epub_max_file_size_mb" integer DEFAULT 100 NOT NULL,
    "file_write_fb2_enabled" boolean DEFAULT false NOT NULL,
    "file_write_fb2_max_file_size_mb" integer DEFAULT 100 NOT NULL,
    "file_write_pdf_enabled" boolean DEFAULT true NOT NULL,
    "file_write_pdf_max_file_size_mb" integer DEFAULT 100 NOT NULL,
    "file_write_cbx_enabled" boolean DEFAULT false NOT NULL,
    "file_write_cbx_max_file_size_mb" integer DEFAULT 500 NOT NULL,
    "file_write_kindle_enabled" boolean DEFAULT false NOT NULL,
    "file_write_kindle_max_file_size_mb" integer DEFAULT 100 NOT NULL,
    "file_write_audio_enabled" boolean DEFAULT false NOT NULL,
    "file_write_audio_max_file_size_mb" integer DEFAULT 500 NOT NULL,
    "file_write_all_files" boolean DEFAULT false NOT NULL,
    "file_write_read_along_enabled" boolean DEFAULT false NOT NULL,
    "file_write_read_along_max_file_size_mb" integer DEFAULT 1000 NOT NULL,
    "file_rename_enabled" boolean DEFAULT false NOT NULL,
    "file_naming_pattern" varchar(500),
    "metadata_fetch_preferences" jsonb,
    "book_metadata_fetch_config" jsonb,
    "book_metadata_fetch_last_run_at" timestamp with time zone,
    "book_metadata_fetch_last_queued_count" integer,
    "scan_mode" varchar(20) DEFAULT 'auto' NOT NULL,
    "poll_interval_seconds" integer DEFAULT 300,
    "koreader_hash_revision" bigint DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "libraries_display_order_nonnegative_chk" CHECK ("libraries"."display_order" >= 0),
    CONSTRAINT "libraries_organization_mode_chk" CHECK ("libraries"."organization_mode" in ('book_per_folder', 'book_per_file')),
    CONSTRAINT "libraries_added_at_source_chk" CHECK ("libraries"."added_at_source" in ('imported', 'file_modified', 'file_created')),
    CONSTRAINT "libraries_reading_threshold_range_chk" CHECK ("libraries"."reading_threshold" >= 0 and "libraries"."reading_threshold" <= 100),
    CONSTRAINT "libraries_mark_finished_percent_range_chk" CHECK ("libraries"."mark_as_finished_percent_complete" >= 0 and "libraries"."mark_as_finished_percent_complete" <= 100),
    CONSTRAINT "libraries_scan_mode_chk" CHECK ("libraries"."scan_mode" in ('auto', 'manual')),
    CONSTRAINT "libraries_poll_interval_nonnegative_chk" CHECK ("libraries"."poll_interval_seconds" is null or "libraries"."poll_interval_seconds" >= 0),
    CONSTRAINT "libraries_file_write_epub_max_size_chk" CHECK ("libraries"."file_write_epub_max_file_size_mb" >= 1),
    CONSTRAINT "libraries_file_write_pdf_max_size_chk" CHECK ("libraries"."file_write_pdf_max_file_size_mb" >= 1),
    CONSTRAINT "libraries_file_write_cbx_max_size_chk" CHECK ("libraries"."file_write_cbx_max_file_size_mb" >= 1),
    CONSTRAINT "libraries_file_write_kindle_max_size_chk" CHECK ("libraries"."file_write_kindle_max_file_size_mb" >= 1),
    CONSTRAINT "libraries_file_write_audio_max_size_chk" CHECK ("libraries"."file_write_audio_max_file_size_mb" >= 1)
);

CREATE TABLE "library_folders" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_id" integer NOT NULL,
    "path" varchar(4096) NOT NULL,
    "scan_state_version" bigint DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "library_folders_id_library_id_unique" UNIQUE ("id", "library_id"),
    CONSTRAINT "library_folders_scan_state_version_nonnegative_chk" CHECK ("library_folders"."scan_state_version" >= 0)
);

CREATE TABLE "library_docks" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_id" integer NOT NULL,
    "folder_name" varchar(255) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "target_folder_id" integer,
    "auto_fetch_metadata" boolean,
    "auto_finalize_enabled" boolean,
    "auto_finalize_threshold" integer,
    "auto_finalize_metadata_mode" varchar(20),
    "auto_join" boolean DEFAULT false NOT NULL,
    "keep_original" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "library_docks_library_id_unique" UNIQUE ("library_id"),
    CONSTRAINT "library_docks_auto_finalize_threshold_chk" CHECK ("library_docks"."auto_finalize_threshold" is null or ("library_docks"."auto_finalize_threshold" >= 50 and "library_docks"."auto_finalize_threshold" <= 100)),
    CONSTRAINT "library_docks_auto_finalize_metadata_mode_chk" CHECK ("library_docks"."auto_finalize_metadata_mode" is null or "library_docks"."auto_finalize_metadata_mode" in ('safe_merge', 'fetched_only', 'embedded_only'))
);

CREATE TABLE "book_files" (
    "id" serial PRIMARY KEY NOT NULL,
    "public_id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "book_id" integer NOT NULL,
    "library_folder_id" integer NOT NULL,
    "absolute_path" varchar(4096) NOT NULL,
    "rel_path" varchar(4096),
    "ino" numeric(20, 0) NOT NULL,
    "size_bytes" bigint,
    "mtime" timestamp with time zone,
    "file_hash" varchar(32),
    "format" varchar(20),
    "role" varchar(20) DEFAULT 'content' NOT NULL,
    "sort_order" integer,
    "duration_seconds" integer,
    "chapter_write_provenance" jsonb,
    "is_fixed_layout" boolean,
    "media_overlay_available" boolean DEFAULT false NOT NULL,
    "media_overlay_duration_seconds" double precision,
    "media_overlay_checked_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_files_role_chk" CHECK ("book_files"."role" in ('content', 'cover', 'metadata', 'supplement')),
    CONSTRAINT "book_files_size_bytes_nonnegative_chk" CHECK ("book_files"."size_bytes" is null or "book_files"."size_bytes" >= 0),
    CONSTRAINT "book_files_duration_seconds_nonnegative_chk" CHECK ("book_files"."duration_seconds" is null or "book_files"."duration_seconds" >= 0),
    CONSTRAINT "book_files_media_overlay_duration_seconds_nonnegative_chk" CHECK ("book_files"."media_overlay_duration_seconds" is null or "book_files"."media_overlay_duration_seconds" >= 0)
);

CREATE TABLE "books" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_id" integer NOT NULL,
    "library_folder_id" integer NOT NULL,
    "primary_file_id" integer,
    "primary_author_sort_name" varchar(500),
    "folder_path" varchar(4096) NOT NULL,
    "status" varchar(20) DEFAULT 'present' NOT NULL,
    "added_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "books_id_library_folder_id_unique" UNIQUE ("id", "library_folder_id"),
    CONSTRAINT "books_status_chk" CHECK ("books"."status" in ('present', 'missing', 'processing'))
);

CREATE TABLE "book_covers" (
    "book_id" integer NOT NULL,
    "medium" varchar(5) NOT NULL,
    "source" varchar(9) NOT NULL,
    "origin" varchar(12) NOT NULL,
    "width" integer,
    "height" integer,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "dormant_since" timestamp with time zone,
    CONSTRAINT "book_covers_book_id_medium_pk" PRIMARY KEY ("book_id", "medium"),
    CONSTRAINT "book_covers_medium_chk" CHECK ("book_covers"."medium" in ('ebook', 'audio')),
    CONSTRAINT "book_covers_source_chk" CHECK ("book_covers"."source" in ('extracted', 'custom')),
    CONSTRAINT "book_covers_origin_chk" CHECK ("book_covers"."origin" in ('embedded', 'folder_image', 'opf', 'provider', 'dock', 'upload', 'legacy')),
    CONSTRAINT "book_covers_width_positive_chk" CHECK ("book_covers"."width" is null or "book_covers"."width" > 0),
    CONSTRAINT "book_covers_height_positive_chk" CHECK ("book_covers"."height" is null or "book_covers"."height" > 0)
);

CREATE TABLE "book_duplicate_dismissals" (
    "user_id" integer NOT NULL,
    "book_id_a" integer NOT NULL,
    "book_id_b" integer NOT NULL,
    "kind" varchar(20) DEFAULT 'duplicate' NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_duplicate_dismissals_user_id_kind_book_id_a_book_id_b_pk" PRIMARY KEY ("user_id", "kind", "book_id_a", "book_id_b"),
    CONSTRAINT "book_duplicate_dismissals_order_chk" CHECK ("book_duplicate_dismissals"."book_id_a" < "book_duplicate_dismissals"."book_id_b"),
    CONSTRAINT "book_duplicate_dismissals_kind_chk" CHECK ("book_duplicate_dismissals"."kind" in ('duplicate', 'other_format', 'other_edition'))
);

CREATE TABLE "book_duplicate_group_members" (
    "group_id" integer NOT NULL,
    "scan_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    CONSTRAINT "book_duplicate_group_members_group_id_book_id_pk" PRIMARY KEY ("group_id", "book_id")
);

CREATE TABLE "book_duplicate_groups" (
    "id" serial PRIMARY KEY NOT NULL,
    "scan_id" integer NOT NULL,
    "root_book_id" integer NOT NULL,
    "kind" varchar(20) DEFAULT 'duplicate' NOT NULL,
    "reasons" text[] NOT NULL,
    "max_title_similarity" real,
    "member_count" integer NOT NULL,
    "confidence" smallint DEFAULT 1 NOT NULL,
    "member_bytes_total" bigint DEFAULT 0 NOT NULL,
    "member_bytes_max" bigint DEFAULT 0 NOT NULL,
    CONSTRAINT "book_duplicate_groups_confidence_chk" CHECK ("book_duplicate_groups"."confidence" between 1 and 4),
    CONSTRAINT "book_duplicate_groups_kind_chk" CHECK ("book_duplicate_groups"."kind" in ('duplicate', 'other_format', 'other_edition'))
);

CREATE TABLE "book_duplicate_pairs" (
    "scan_id" integer NOT NULL,
    "group_id" integer,
    "book_id_a" integer NOT NULL,
    "book_id_b" integer NOT NULL,
    "kind" varchar(20) DEFAULT 'duplicate' NOT NULL,
    "reasons" text[] NOT NULL,
    "title_similarity" real,
    CONSTRAINT "book_duplicate_pairs_scan_id_kind_book_id_a_book_id_b_pk" PRIMARY KEY ("scan_id", "kind", "book_id_a", "book_id_b"),
    CONSTRAINT "book_duplicate_pairs_order_chk" CHECK ("book_duplicate_pairs"."book_id_a" < "book_duplicate_pairs"."book_id_b"),
    CONSTRAINT "book_duplicate_pairs_kind_chk" CHECK ("book_duplicate_pairs"."kind" in ('duplicate', 'other_format', 'other_edition'))
);

CREATE TABLE "book_duplicate_resolutions" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "scan_id" integer,
    "status" varchar(20) DEFAULT 'running' NOT NULL,
    "total" integer DEFAULT 0 NOT NULL,
    "processed" integer DEFAULT 0 NOT NULL,
    "current_group_id" integer,
    "outcomes" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "error_code" varchar(64),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "finished_at" timestamp with time zone,
    CONSTRAINT "book_duplicate_resolutions_status_chk" CHECK ("book_duplicate_resolutions"."status" in ('running', 'completed', 'failed')),
    CONSTRAINT "book_duplicate_resolutions_counts_chk" CHECK ("book_duplicate_resolutions"."processed" >= 0 and "book_duplicate_resolutions"."total" >= 0)
);

CREATE TABLE "book_duplicate_scan_keys" (
    "scan_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "kind" varchar(20) NOT NULL,
    "value" text NOT NULL,
    CONSTRAINT "book_duplicate_scan_keys_scan_id_book_id_kind_value_pk" PRIMARY KEY ("scan_id", "book_id", "kind", "value"),
    CONSTRAINT "book_duplicate_scan_keys_kind_chk" CHECK ("book_duplicate_scan_keys"."kind" in ('file_hash', 'isbn', 'exact_metadata', 'of_work', 'of_title', 'of_series'))
);

CREATE TABLE "book_duplicate_scans" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "library_ids" integer[] NOT NULL,
    "requested_library_id" integer,
    "similarity_percent" integer NOT NULL,
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "processed_books" integer DEFAULT 0 NOT NULL,
    "total_books" integer,
    "total_groups" integer,
    "total_extra_copies" integer,
    "total_reclaimable_bytes" bigint,
    "total_other_format_pairs" integer,
    "total_other_edition_pairs" integer,
    "error_code" varchar(50),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "completed_at" timestamp with time zone,
    CONSTRAINT "book_duplicate_scans_similarity_chk" CHECK ("book_duplicate_scans"."similarity_percent" between 70 and 100),
    CONSTRAINT "book_duplicate_scans_status_chk" CHECK ("book_duplicate_scans"."status" in ('queued', 'running', 'completed', 'failed'))
);

CREATE TABLE "book_link_groups" (
    "id" serial PRIMARY KEY NOT NULL,
    "lead_book_id" integer,
    "created_by_user_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "book_links" (
    "book_id" integer PRIMARY KEY NOT NULL,
    "group_id" integer NOT NULL,
    "linked_by_user_id" integer,
    "linked_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "book_merge_jobs" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_id" integer NOT NULL,
    "library_ids" integer[],
    "target_book_id" integer NOT NULL,
    "destination_book_id" integer,
    "source_book_ids" integer[] NOT NULL,
    "requested_by_user_id" integer,
    "status" varchar(20) DEFAULT 'planned' NOT NULL,
    "plan" jsonb NOT NULL,
    "moves" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "outcomes" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "result" jsonb,
    "current_source_book_id" integer,
    "processed" integer DEFAULT 0 NOT NULL,
    "total" integer DEFAULT 0 NOT NULL,
    "error_code" varchar(64),
    "error" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "finished_at" timestamp with time zone,
    CONSTRAINT "book_merge_jobs_status_chk" CHECK ("book_merge_jobs"."status" in ('planned', 'moving', 'committing', 'committed', 'done', 'failed', 'rolled_back')),
    CONSTRAINT "book_merge_jobs_counts_nonnegative_chk" CHECK ("book_merge_jobs"."processed" >= 0 and "book_merge_jobs"."total" >= 0)
);

CREATE TABLE "book_merges" (
    "source_book_id" integer PRIMARY KEY NOT NULL,
    "target_book_id" integer NOT NULL,
    "library_id" integer NOT NULL,
    "merged_by_user_id" integer,
    "merged_at" timestamp with time zone DEFAULT now() NOT NULL,
    "job_id" integer,
    "snapshot" jsonb NOT NULL
);

CREATE TABLE "book_move_jobs" (
    "id" serial PRIMARY KEY NOT NULL,
    "started_by" integer NOT NULL,
    "target_library_id" integer NOT NULL,
    "target_folder_id" integer NOT NULL,
    "source_library_ids" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "status" varchar(20) DEFAULT 'running' NOT NULL,
    "total_books" integer DEFAULT 0 NOT NULL,
    "succeeded" integer DEFAULT 0 NOT NULL,
    "merged" integer DEFAULT 0 NOT NULL,
    "failed" integer DEFAULT 0 NOT NULL,
    "skipped" integer DEFAULT 0 NOT NULL,
    "error" text,
    "started_at" timestamp with time zone DEFAULT now() NOT NULL,
    "finished_at" timestamp with time zone,
    CONSTRAINT "book_move_jobs_status_chk" CHECK ("book_move_jobs"."status" in ('running', 'completed', 'failed', 'interrupted')),
    CONSTRAINT "book_move_jobs_counts_nonnegative_chk" CHECK ("book_move_jobs"."total_books" >= 0 and "book_move_jobs"."succeeded" >= 0 and "book_move_jobs"."merged" >= 0 and "book_move_jobs"."failed" >= 0 and "book_move_jobs"."skipped" >= 0)
);

CREATE TABLE "collection_books" (
    "collection_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "added_at" timestamp with time zone DEFAULT now() NOT NULL,
    "position" bigserial NOT NULL,
    CONSTRAINT "collection_books_collection_id_book_id_pk" PRIMARY KEY ("collection_id", "book_id")
);

CREATE TABLE "collections" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "name" text NOT NULL,
    "icon" text,
    "description" text,
    "is_public" boolean DEFAULT false NOT NULL,
    "cover_aspect_ratio" varchar(10) DEFAULT '2/3' NOT NULL,
    "sync_to_kobo" boolean DEFAULT false NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "smart_scope_kobo_subscriptions" (
    "user_id" integer NOT NULL,
    "smart_scope_id" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "smart_scope_kobo_subscriptions_user_id_smart_scope_id_pk" PRIMARY KEY ("user_id", "smart_scope_id")
);

CREATE TABLE "smart_scopes" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "name" varchar(255) NOT NULL,
    "icon" varchar(100),
    "filter" jsonb,
    "default_sort" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "is_public" boolean DEFAULT false NOT NULL,
    "cover_aspect_ratio" varchar(10) DEFAULT '2/3' NOT NULL,
    "sync_to_kobo" boolean DEFAULT false NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "smart_scopes_user_id_name_unique" UNIQUE ("user_id", "name")
);

CREATE TABLE "book_series" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(500) NOT NULL,
    "normalized_name" varchar(500) NOT NULL,
    "kind" varchar(12) DEFAULT 'books' NOT NULL,
    "issue_naming" jsonb,
    "expected_book_count" integer,
    "expected_book_count_source" varchar(50),
    "expected_book_count_updated_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_series_kind_chk" CHECK ("book_series"."kind" in ('books', 'periodical')),
    CONSTRAINT "book_series_expected_book_count_range_chk" CHECK ("book_series"."expected_book_count" IS NULL OR ("book_series"."expected_book_count" >= 1 AND "book_series"."expected_book_count" <= 10000))
);

CREATE TABLE "book_series_memberships" (
    "book_id" integer NOT NULL,
    "series_id" integer NOT NULL,
    "series_index" varchar(20),
    "series_unit" varchar(10),
    "series_volume_index" varchar(20),
    "series_order_date" date,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_series_memberships_book_id_series_id_pk" PRIMARY KEY ("book_id", "series_id"),
    CONSTRAINT "book_series_memberships_display_order_nonnegative_chk" CHECK ("book_series_memberships"."display_order" >= 0),
    CONSTRAINT "book_series_memberships_series_index_format_chk" CHECK ("book_series_memberships"."series_index" is null or "book_series_memberships"."series_index" ~ '^[0-9]+([.][0-9]+)?$'),
    CONSTRAINT "book_series_memberships_series_unit_chk" CHECK ("book_series_memberships"."series_unit" is null or "book_series_memberships"."series_unit" in ('volume', 'chapter', 'issue')),
    CONSTRAINT "book_series_memberships_series_volume_index_format_chk" CHECK ("book_series_memberships"."series_volume_index" is null or "book_series_memberships"."series_volume_index" ~ '^[0-9]+([.][0-9]+)?$')
);

CREATE TABLE "author_enrichment_queue" (
    "author_id" integer PRIMARY KEY NOT NULL,
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "reason" varchar(50) DEFAULT 'unknown' NOT NULL,
    "attempt_count" integer DEFAULT 0 NOT NULL,
    "next_attempt_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_attempt_at" timestamp with time zone,
    "last_success_at" timestamp with time zone,
    "last_error" text,
    "last_http_status" integer,
    "ignore_cache" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "author_enrichment_queue_status_chk" CHECK ("author_enrichment_queue"."status" in ('queued', 'processing', 'rate_limited', 'failed', 'done')),
    CONSTRAINT "author_enrichment_queue_reason_chk" CHECK ("author_enrichment_queue"."reason" in ('unknown', 'metadata_replace', 'manual_backfill', 'manual_backfill_all', 'author_rename', 'author_merge_target')),
    CONSTRAINT "author_enrichment_queue_attempt_count_nonnegative_chk" CHECK ("author_enrichment_queue"."attempt_count" >= 0)
);

CREATE TABLE "authors" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(500) NOT NULL,
    "sort_name" varchar(500),
    "description" text,
    "gender" varchar(32),
    "has_photo" boolean DEFAULT false NOT NULL,
    "birth_date" date,
    "birth_year" integer,
    "death_date" date,
    "death_year" integer,
    "website" varchar(2048),
    "genres" text[],
    "influences" text[],
    "metadata_provider" varchar(50),
    "metadata_provider_id" varchar(128),
    "metadata_provider_pinned" boolean DEFAULT false NOT NULL,
    "last_enriched_at" timestamp with time zone,
    CONSTRAINT "authors_name_unique" UNIQUE ("name"),
    CONSTRAINT "authors_gender_chk" CHECK ("authors"."gender" is null or "authors"."gender" in ('female', 'male', 'non_binary'))
);

CREATE TABLE "book_authors" (
    "book_id" integer NOT NULL,
    "author_id" integer NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    CONSTRAINT "book_authors_book_id_author_id_pk" PRIMARY KEY ("book_id", "author_id")
);

CREATE TABLE "book_chapter_jobs" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "book_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "kind" varchar(10) NOT NULL,
    "base_revision" varchar(64) NOT NULL,
    "status" varchar(12) DEFAULT 'queued' NOT NULL,
    "files_written" integer DEFAULT 0 NOT NULL,
    "files_total" integer DEFAULT 0 NOT NULL,
    "result" jsonb,
    "error_code" varchar(100),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "book_chapter_versions" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_id" integer NOT NULL,
    "chapters" jsonb NOT NULL,
    "source" varchar(20) NOT NULL,
    "chapter_count" integer NOT NULL,
    "created_by" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "book_community_ratings" (
    "book_id" integer NOT NULL,
    "provider" varchar(50) NOT NULL,
    "rating" real NOT NULL,
    "rating_count" integer,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_community_ratings_book_id_provider_pk" PRIMARY KEY ("book_id", "provider"),
    CONSTRAINT "book_community_ratings_rating_range_chk" CHECK ("book_community_ratings"."rating" >= 0 and "book_community_ratings"."rating" <= 5),
    CONSTRAINT "book_community_ratings_count_nonnegative_chk" CHECK ("book_community_ratings"."rating_count" is null or "book_community_ratings"."rating_count" >= 0)
);

CREATE TABLE "book_genres" (
    "book_id" integer NOT NULL,
    "genre_id" integer NOT NULL,
    CONSTRAINT "book_genres_book_id_genre_id_pk" PRIMARY KEY ("book_id", "genre_id")
);

CREATE TABLE "book_metadata" (
    "book_id" integer PRIMARY KEY NOT NULL,
    "title" varchar(1000),
    "subtitle" varchar(1000),
    "description" text,
    "isbn10" varchar(10),
    "isbn13" varchar(13),
    "publisher" varchar(500),
    "published_date" date,
    "published_year" integer,
    "published_date_precision" varchar(5),
    "issue_end_date" date,
    "issue_number_end" varchar(20),
    "issue_label" varchar(200),
    "issue_special" boolean DEFAULT false NOT NULL,
    "original_published_year" integer,
    "edition_name" varchar(500),
    "language" varchar(100),
    "page_count" integer,
    "series_id" integer,
    "series_name" varchar(500),
    "series_index" varchar(20),
    "series_unit" varchar(10),
    "series_volume_index" varchar(20),
    "series_order_date" date,
    "rating" integer,
    "cover_source" varchar(9),
    "google_books_id" varchar(50),
    "goodreads_id" varchar(50),
    "amazon_id" varchar(20),
    "hardcover_id" varchar(255),
    "hardcover_edition_id" varchar(50),
    "open_library_id" varchar(50),
    "itunes_id" varchar(50),
    "kobo_id" varchar(255),
    "metadata_score" integer,
    "last_metadata_fetch_at" timestamp with time zone,
    "embedding" vector(256),
    "last_written_at" timestamp with time zone,
    "duration_seconds" integer,
    "abridged" boolean DEFAULT false NOT NULL,
    "audible_id" varchar(20),
    "librofm_id" varchar(50),
    "comicvine_id" varchar(50),
    "ranobedb_id" varchar(50),
    "lubimyczytac_id" text,
    "aladin_id" varchar(20),
    "chapters" jsonb,
    "chapter_count" integer GENERATED ALWAYS AS (CASE WHEN jsonb_typeof(chapters) = 'array' THEN jsonb_array_length(chapters) ELSE 0 END) STORED,
    "numbered_chapter_count" integer GENERATED ALWAYS AS (CASE WHEN jsonb_typeof(chapters) = 'array' THEN jsonb_array_length(jsonb_path_query_array(chapters, '$[*] ? (@.title like_regex "^[[:space:]]*((track|disc|cd|part)[[:space:]]*)?[#._-]*[[:space:]]*[0-9]+([[:space:]]*(of|/)[[:space:]]*[0-9]+)?[[:space:]]*$" flag "i")')) ELSE 0 END) STORED,
    "manifest_legacy_recorded" boolean DEFAULT false NOT NULL,
    "chapters_source" varchar(20),
    "chapters_updated_at" timestamp with time zone,
    "chapters_updated_by" integer,
    "locked_fields" text[] DEFAULT '{}'::text[] NOT NULL,
    "cover_updated_at" timestamp with time zone,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_metadata_rating_range_chk" CHECK ("book_metadata"."rating" is null or ("book_metadata"."rating" >= 1 and "book_metadata"."rating" <= 10)),
    CONSTRAINT "book_metadata_published_date_range_chk" CHECK ("book_metadata"."published_date" is null or (extract(year from "book_metadata"."published_date") >= 1000 and extract(year from "book_metadata"."published_date") <= 2200)),
    CONSTRAINT "book_metadata_published_year_range_chk" CHECK ("book_metadata"."published_year" is null or ("book_metadata"."published_year" >= 1000 and "book_metadata"."published_year" <= 2200)),
    CONSTRAINT "book_metadata_original_published_year_range_chk" CHECK ("book_metadata"."original_published_year" is null or ("book_metadata"."original_published_year" >= 1000 and "book_metadata"."original_published_year" <= 2200)),
    CONSTRAINT "book_metadata_published_date_precision_chk" CHECK ("book_metadata"."published_date_precision" is null or "book_metadata"."published_date_precision" in ('day', 'month', 'year')),
    CONSTRAINT "book_metadata_issue_number_end_format_chk" CHECK ("book_metadata"."issue_number_end" is null or "book_metadata"."issue_number_end" ~ '^[0-9]+([.][0-9]+)?$'),
    CONSTRAINT "book_metadata_page_count_nonnegative_chk" CHECK ("book_metadata"."page_count" is null or "book_metadata"."page_count" >= 0),
    CONSTRAINT "book_metadata_series_index_format_chk" CHECK ("book_metadata"."series_index" is null or "book_metadata"."series_index" ~ '^[0-9]+([.][0-9]+)?$'),
    CONSTRAINT "book_metadata_series_unit_chk" CHECK ("book_metadata"."series_unit" is null or "book_metadata"."series_unit" in ('volume', 'chapter', 'issue')),
    CONSTRAINT "book_metadata_series_volume_index_format_chk" CHECK ("book_metadata"."series_volume_index" is null or "book_metadata"."series_volume_index" ~ '^[0-9]+([.][0-9]+)?$'),
    CONSTRAINT "book_metadata_duration_seconds_nonnegative_chk" CHECK ("book_metadata"."duration_seconds" is null or "book_metadata"."duration_seconds" >= 0),
    CONSTRAINT "book_metadata_cover_source_chk" CHECK ("book_metadata"."cover_source" is null or "book_metadata"."cover_source" in ('extracted', 'custom'))
);

CREATE TABLE "book_metadata_fetch_queue" (
    "book_id" integer PRIMARY KEY NOT NULL,
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "reason" varchar(50) DEFAULT 'manual_trigger' NOT NULL,
    "attempt_count" integer DEFAULT 0 NOT NULL,
    "last_attempt_at" timestamp with time zone,
    "last_error" text,
    "last_http_status" integer,
    "ignore_cache" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_metadata_fetch_queue_status_chk" CHECK ("book_metadata_fetch_queue"."status" in ('queued', 'processing', 'failed')),
    CONSTRAINT "book_metadata_fetch_queue_reason_chk" CHECK ("book_metadata_fetch_queue"."reason" in ('event_import', 'manual_trigger', 'manual_retry')),
    CONSTRAINT "book_metadata_fetch_queue_attempt_count_nonnegative_chk" CHECK ("book_metadata_fetch_queue"."attempt_count" >= 0)
);

CREATE TABLE "book_provider_ids" (
    "book_id" integer NOT NULL,
    "provider" varchar(32) NOT NULL,
    "external_id" varchar(512) NOT NULL,
    "source_url" varchar(2048),
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_provider_ids_book_id_provider_pk" PRIMARY KEY ("book_id", "provider")
);

CREATE TABLE "book_tags" (
    "book_id" integer NOT NULL,
    "tag_id" integer NOT NULL,
    CONSTRAINT "book_tags_book_id_tag_id_pk" PRIMARY KEY ("book_id", "tag_id")
);

CREATE TABLE "chapter_lookup_queue" (
    "claim_token" uuid DEFAULT gen_random_uuid() NOT NULL,
    "book_id" integer PRIMARY KEY NOT NULL,
    "user_id" integer,
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "reason" varchar(40),
    "result" jsonb,
    "attempt_count" integer DEFAULT 0 NOT NULL,
    "last_error" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "finished_at" timestamp with time zone,
    "available_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "genres" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(200) NOT NULL,
    CONSTRAINT "genres_name_unique" UNIQUE ("name")
);

CREATE TABLE "tags" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(200) NOT NULL,
    CONSTRAINT "tags_name_unique" UNIQUE ("name")
);

CREATE TABLE "book_narrators" (
    "book_id" integer NOT NULL,
    "narrator_id" integer NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    CONSTRAINT "book_narrators_book_id_narrator_id_pk" PRIMARY KEY ("book_id", "narrator_id")
);

CREATE TABLE "narrators" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(500) NOT NULL,
    "sort_name" varchar(500),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "narrators_name_unique" UNIQUE ("name")
);

CREATE TABLE "library_dir_scan_state" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_folder_id" integer NOT NULL,
    "dir_path" varchar(4096) NOT NULL,
    "last_seen_mtime_ms" bigint NOT NULL
);

CREATE TABLE "scan_jobs" (
    "id" serial PRIMARY KEY NOT NULL,
    "library_id" integer NOT NULL,
    "status" varchar(20) DEFAULT 'running' NOT NULL,
    "triggered_by" varchar(20) NOT NULL,
    "added_count" integer DEFAULT 0 NOT NULL,
    "updated_count" integer DEFAULT 0 NOT NULL,
    "missing_count" integer DEFAULT 0 NOT NULL,
    "error_message" text,
    "started_at" timestamp with time zone DEFAULT now() NOT NULL,
    "completed_at" timestamp with time zone,
    CONSTRAINT "scan_jobs_status_chk" CHECK ("scan_jobs"."status" in ('running', 'completed', 'failed')),
    CONSTRAINT "scan_jobs_triggered_by_chk" CHECK ("scan_jobs"."triggered_by" in ('manual', 'watcher', 'schedule')),
    CONSTRAINT "scan_jobs_added_count_nonnegative_chk" CHECK ("scan_jobs"."added_count" >= 0),
    CONSTRAINT "scan_jobs_updated_count_nonnegative_chk" CHECK ("scan_jobs"."updated_count" >= 0),
    CONSTRAINT "scan_jobs_missing_count_nonnegative_chk" CHECK ("scan_jobs"."missing_count" >= 0)
);

CREATE TABLE "annotation_positions" (
    "id" serial PRIMARY KEY NOT NULL,
    "annotation_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer,
    "format" varchar(12) NOT NULL,
    "pos0" text,
    "pos1" text,
    "status" varchar(10) DEFAULT 'exact' NOT NULL,
    "converter_version" integer,
    "extras" jsonb,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "annotation_positions_format_chk" CHECK ("annotation_positions"."format" in ('cfi', 'xpointer', 'pdf', 'kobo_span', 'page')),
    CONSTRAINT "annotation_positions_status_chk" CHECK ("annotation_positions"."status" in ('exact', 'repaired', 'failed', 'pending')),
    CONSTRAINT "annotation_positions_pos0_chk" CHECK ("annotation_positions"."status" in ('failed', 'pending') or "annotation_positions"."pos0" is not null)
);

CREATE TABLE "annotation_sync_state" (
    "id" serial PRIMARY KEY NOT NULL,
    "annotation_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "source" varchar(10) NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "external_key" varchar(64) NOT NULL,
    "external_created_at" varchar(19),
    "last_applied_version" integer DEFAULT 0 NOT NULL,
    "device_content" jsonb,
    "served_clock" smallint DEFAULT 0 NOT NULL,
    "delete_acked_at" timestamp with time zone,
    "first_synced_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_synced_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "annotation_sync_state_source_chk" CHECK ("annotation_sync_state"."source" in ('koreader', 'kobo'))
);

CREATE TABLE "annotations" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "text" text NOT NULL,
    "color" varchar(20) DEFAULT 'yellow' NOT NULL,
    "style" varchar(20) DEFAULT 'highlight' NOT NULL,
    "note" text,
    "chapter_title" varchar(500),
    "origin" varchar(10) DEFAULT 'web' NOT NULL,
    "version" integer DEFAULT 1 NOT NULL,
    "deleted_at" timestamp with time zone,
    "device_created_at" varchar(19),
    "device_updated_at" varchar(19),
    "content_updated_at" timestamp with time zone,
    "source_created_at" timestamp with time zone,
    "starred_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "annotations_style_chk" CHECK ("annotations"."style" in ('highlight', 'underline', 'strikethrough', 'squiggly', 'invert')),
    CONSTRAINT "annotations_origin_chk" CHECK ("annotations"."origin" in ('web', 'koreader', 'kobo', 'import'))
);

CREATE TABLE "audiobook_manifest_revisions" (
    "book_id" integer NOT NULL,
    "revision" varchar(64) NOT NULL,
    "positions_key" varchar(64) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "audiobook_manifest_revisions_book_id_revision_pk" PRIMARY KEY ("book_id", "revision")
);

CREATE TABLE "audiobook_progress" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "percentage" real DEFAULT 0 NOT NULL,
    "current_file_id" integer NOT NULL,
    "position_seconds" real DEFAULT 0 NOT NULL,
    "revision" integer DEFAULT 1 NOT NULL,
    "captured_at" timestamp with time zone DEFAULT now() NOT NULL,
    "operation_id" uuid,
    "manifest_revision" varchar(64),
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "audiobook_progress_user_id_book_id_pk" PRIMARY KEY ("user_id", "book_id"),
    CONSTRAINT "audiobook_progress_percentage_range_chk" CHECK ("audiobook_progress"."percentage" >= 0 and "audiobook_progress"."percentage" <= 100),
    CONSTRAINT "audiobook_progress_position_seconds_nonnegative_chk" CHECK ("audiobook_progress"."position_seconds" >= 0),
    CONSTRAINT "audiobook_progress_revision_positive_chk" CHECK ("audiobook_progress"."revision" >= 1)
);

CREATE TABLE "book_journal_entries" (
    "id" serial PRIMARY KEY NOT NULL,
    "client_id" uuid NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "body" text NOT NULL,
    "quote" text,
    "chapter_title" varchar(500),
    "position_percent" real,
    "cfi" varchar(2000),
    "position_seconds" real,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "book_journal_entries_body_length_chk" CHECK (char_length("book_journal_entries"."body") between 1 and 10000),
    CONSTRAINT "book_journal_entries_quote_length_chk" CHECK ("book_journal_entries"."quote" is null or char_length("book_journal_entries"."quote") <= 5000),
    CONSTRAINT "book_journal_entries_position_percent_range_chk" CHECK ("book_journal_entries"."position_percent" is null or ("book_journal_entries"."position_percent" >= 0 and "book_journal_entries"."position_percent" <= 100)),
    CONSTRAINT "book_journal_entries_position_seconds_nonnegative_chk" CHECK ("book_journal_entries"."position_seconds" is null or "book_journal_entries"."position_seconds" >= 0)
);

CREATE TABLE "bookmarks" (
    "id" serial PRIMARY KEY NOT NULL,
    "client_id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "book_file_id" integer,
    "cfi" varchar(2000),
    "title" varchar(500) NOT NULL,
    "note" text,
    "chapter_id" varchar(80),
    "position_seconds" real,
    "origin" varchar(10) DEFAULT 'web' NOT NULL,
    "device_pos" varchar(4000),
    "pageno" integer,
    "page_index" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "bookmarks_origin_chk" CHECK ("bookmarks"."origin" in ('web', 'koreader', 'kobo')),
    CONSTRAINT "bookmarks_page_index_chk" CHECK ("bookmarks"."page_index" is null or ("bookmarks"."page_index" >= 0 and "bookmarks"."cfi" is null and "bookmarks"."position_seconds" is null))
);

CREATE TABLE "reader_default_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "format_group" varchar(10) NOT NULL,
    "settings" jsonb NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "reader_default_preferences_format_group_chk" CHECK ("reader_default_preferences"."format_group" in ('epub', 'pdf', 'cbx', 'audio'))
);

CREATE TABLE "reader_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "settings" jsonb NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "reading_attempts" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer,
    "started_on" date,
    "ended_on" date,
    "outcome" varchar(20),
    "origin" varchar(20) NOT NULL,
    "external_provider" varchar(40),
    "external_id" varchar(255),
    "rating" smallint,
    "rating_exact" real,
    "cawpile_variant" varchar(20),
    "cawpile_c" smallint,
    "cawpile_a" smallint,
    "cawpile_w" smallint,
    "cawpile_p" smallint,
    "cawpile_i" smallint,
    "cawpile_l" smallint,
    "cawpile_e" smallint,
    "cawpile_score_tenths" smallint GENERATED ALWAYS AS (round((cawpile_c + cawpile_a + cawpile_w + cawpile_p + cawpile_i + cawpile_l + cawpile_e) * 10 / 7.0)::smallint) STORED,
    "book_title_snapshot" varchar(1000),
    "book_authors_snapshot" text,
    "book_format_snapshot" varchar(20),
    "book_page_count_snapshot" integer,
    "book_library_id_snapshot" integer,
    "book_removed_at" timestamp with time zone,
    "deleted_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "reading_attempts_outcome_chk" CHECK ("reading_attempts"."outcome" is null or "reading_attempts"."outcome" in ('completed', 'skimmed', 'abandoned')),
    CONSTRAINT "reading_attempts_origin_chk" CHECK ("reading_attempts"."origin" in ('manual', 'bookorbit', 'kobo', 'koreader', 'hardcover', 'migration')),
    CONSTRAINT "reading_attempts_end_after_start_chk" CHECK ("reading_attempts"."ended_on" is null or "reading_attempts"."started_on" is null or "reading_attempts"."ended_on" >= "reading_attempts"."started_on"),
    CONSTRAINT "reading_attempts_closed_has_outcome_chk" CHECK ("reading_attempts"."ended_on" is null or "reading_attempts"."outcome" is not null),
    CONSTRAINT "reading_attempts_rating_range_chk" CHECK ("reading_attempts"."rating" is null or ("reading_attempts"."rating" >= 1 and "reading_attempts"."rating" <= 5)),
    CONSTRAINT "reading_attempts_rating_exact_chk" CHECK ("reading_attempts"."rating_exact" is null or ("reading_attempts"."rating_exact" in (0.5, 1.5, 2.5, 3.5, 4.5) and "reading_attempts"."rating" is not null and "reading_attempts"."rating" = ceil("reading_attempts"."rating_exact"))),
    CONSTRAINT "reading_attempts_cawpile_variant_chk" CHECK ("reading_attempts"."cawpile_variant" is null or "reading_attempts"."cawpile_variant" in ('fiction', 'nonfiction')),
    CONSTRAINT "reading_attempts_cawpile_complete_chk" CHECK (num_nulls("reading_attempts"."cawpile_variant", "reading_attempts"."cawpile_c", "reading_attempts"."cawpile_a", "reading_attempts"."cawpile_w", "reading_attempts"."cawpile_p", "reading_attempts"."cawpile_i", "reading_attempts"."cawpile_l", "reading_attempts"."cawpile_e") in (0, 8)),
    CONSTRAINT "reading_attempts_cawpile_range_chk" CHECK (least("reading_attempts"."cawpile_c", "reading_attempts"."cawpile_a", "reading_attempts"."cawpile_w", "reading_attempts"."cawpile_p", "reading_attempts"."cawpile_i", "reading_attempts"."cawpile_l", "reading_attempts"."cawpile_e") >= 1 and greatest("reading_attempts"."cawpile_c", "reading_attempts"."cawpile_a", "reading_attempts"."cawpile_w", "reading_attempts"."cawpile_p", "reading_attempts"."cawpile_i", "reading_attempts"."cawpile_l", "reading_attempts"."cawpile_e") <= 10)
);

CREATE TABLE "reading_progress" (
    "book_file_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "percentage" real DEFAULT 0 NOT NULL,
    "cfi" varchar(2000),
    "page_number" integer,
    "position_seconds" real,
    "media_overlay_fragment" varchar(4096),
    "media_overlay_section_index" integer,
    "kobo_location_source" varchar(4096),
    "kobo_location_type" varchar(64),
    "kobo_location_value" varchar(255),
    "kobo_content_source_progress_percent" real,
    "koreader_progress" text,
    "narration_percentage" real,
    "narration_updated_at" timestamp with time zone,
    "text_updated_at" timestamp with time zone,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_read_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "reading_progress_book_file_id_user_id_pk" PRIMARY KEY ("book_file_id", "user_id"),
    CONSTRAINT "reading_progress_percentage_range_chk" CHECK ("reading_progress"."percentage" >= 0 and "reading_progress"."percentage" <= 100),
    CONSTRAINT "reading_progress_page_number_nonnegative_chk" CHECK ("reading_progress"."page_number" is null or "reading_progress"."page_number" >= 0),
    CONSTRAINT "reading_progress_position_seconds_nonnegative_chk" CHECK ("reading_progress"."position_seconds" is null or "reading_progress"."position_seconds" >= 0),
    CONSTRAINT "reading_progress_media_overlay_section_index_nonnegative_chk" CHECK ("reading_progress"."media_overlay_section_index" is null or "reading_progress"."media_overlay_section_index" >= 0),
    CONSTRAINT "reading_progress_kobo_content_source_progress_range_chk" CHECK ("reading_progress"."kobo_content_source_progress_percent" is null or ("reading_progress"."kobo_content_source_progress_percent" >= 0 and "reading_progress"."kobo_content_source_progress_percent" <= 100)),
    CONSTRAINT "reading_progress_narration_percentage_range_chk" CHECK ("reading_progress"."narration_percentage" is null or ("reading_progress"."narration_percentage" >= 0 and "reading_progress"."narration_percentage" <= 100))
);

CREATE TABLE "reading_session_sync_cursors" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "source" varchar(32) NOT NULL,
    "source_device_key" varchar(128) NOT NULL,
    "counter" integer NOT NULL,
    "generation" integer DEFAULT 0 NOT NULL,
    "last_modified" timestamp with time zone NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "reading_session_sync_cursors_user_id_book_id_source_source_device_key_pk" PRIMARY KEY ("user_id", "book_id", "source", "source_device_key"),
    CONSTRAINT "rssc_counter_nonnegative_chk" CHECK ("reading_session_sync_cursors"."counter" >= 0),
    CONSTRAINT "rssc_generation_nonnegative_chk" CHECK ("reading_session_sync_cursors"."generation" >= 0)
);

CREATE TABLE "reading_sessions" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer,
    "file_format_snapshot" varchar(20),
    "book_id" integer NOT NULL,
    "attempt_id" integer,
    "session_id" varchar(64) NOT NULL,
    "source" varchar(10),
    "source_device_key" varchar(128),
    "session_type" varchar(20) DEFAULT 'read' NOT NULL,
    "started_at" timestamp with time zone NOT NULL,
    "ended_at" timestamp with time zone NOT NULL,
    "duration_seconds" integer NOT NULL,
    "progress_delta" real,
    "end_progress" real,
    "sync_interval_started_at" timestamp with time zone,
    CONSTRAINT "reading_sessions_source_chk" CHECK ("reading_sessions"."source" in ('web', 'ios', 'watchos', 'android', 'koreader', 'manual', 'kobo')),
    CONSTRAINT "reading_sessions_duration_seconds_nonnegative_chk" CHECK ("reading_sessions"."duration_seconds" >= 0),
    CONSTRAINT "reading_sessions_end_progress_range_chk" CHECK ("reading_sessions"."end_progress" is null or ("reading_sessions"."end_progress" >= 0 and "reading_sessions"."end_progress" <= 100)),
    CONSTRAINT "reading_sessions_ended_after_started_chk" CHECK ("reading_sessions"."ended_at" >= "reading_sessions"."started_at")
);

CREATE TABLE "user_book_notes" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "note" text,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_book_notes_user_id_book_id_pk" PRIMARY KEY ("user_id", "book_id"),
    CONSTRAINT "user_book_notes_note_length_chk" CHECK ("user_book_notes"."note" is null or char_length("user_book_notes"."note") <= 10000)
);

CREATE TABLE "user_book_ratings" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "rating" integer,
    "rating_exact" real,
    "cawpile_variant" varchar(20),
    "cawpile_c" smallint,
    "cawpile_a" smallint,
    "cawpile_w" smallint,
    "cawpile_p" smallint,
    "cawpile_i" smallint,
    "cawpile_l" smallint,
    "cawpile_e" smallint,
    "cawpile_score_tenths" smallint GENERATED ALWAYS AS (round((cawpile_c + cawpile_a + cawpile_w + cawpile_p + cawpile_i + cawpile_l + cawpile_e) * 10 / 7.0)::smallint) STORED,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_book_ratings_user_id_book_id_pk" PRIMARY KEY ("user_id", "book_id"),
    CONSTRAINT "user_book_ratings_rating_range_chk" CHECK ("user_book_ratings"."rating" is null or ("user_book_ratings"."rating" >= 1 and "user_book_ratings"."rating" <= 5)),
    CONSTRAINT "user_book_ratings_rating_exact_chk" CHECK ("user_book_ratings"."rating_exact" is null or ("user_book_ratings"."rating_exact" in (0.5, 1.5, 2.5, 3.5, 4.5) and "user_book_ratings"."rating" is not null and "user_book_ratings"."rating" = ceil("user_book_ratings"."rating_exact"))),
    CONSTRAINT "user_book_ratings_cawpile_variant_chk" CHECK ("user_book_ratings"."cawpile_variant" is null or "user_book_ratings"."cawpile_variant" in ('fiction', 'nonfiction')),
    CONSTRAINT "user_book_ratings_cawpile_complete_chk" CHECK (num_nulls("user_book_ratings"."cawpile_variant", "user_book_ratings"."cawpile_c", "user_book_ratings"."cawpile_a", "user_book_ratings"."cawpile_w", "user_book_ratings"."cawpile_p", "user_book_ratings"."cawpile_i", "user_book_ratings"."cawpile_l", "user_book_ratings"."cawpile_e") in (0, 8)),
    CONSTRAINT "user_book_ratings_cawpile_range_chk" CHECK (least("user_book_ratings"."cawpile_c", "user_book_ratings"."cawpile_a", "user_book_ratings"."cawpile_w", "user_book_ratings"."cawpile_p", "user_book_ratings"."cawpile_i", "user_book_ratings"."cawpile_l", "user_book_ratings"."cawpile_e") >= 1 and greatest("user_book_ratings"."cawpile_c", "user_book_ratings"."cawpile_a", "user_book_ratings"."cawpile_w", "user_book_ratings"."cawpile_p", "user_book_ratings"."cawpile_i", "user_book_ratings"."cawpile_l", "user_book_ratings"."cawpile_e") <= 10)
);

CREATE TABLE "user_book_read_aloud_sync_settings" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "mode" varchar(20) DEFAULT 'auto' NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_book_read_aloud_sync_settings_user_id_book_id_pk" PRIMARY KEY ("user_id", "book_id"),
    CONSTRAINT "user_book_read_aloud_sync_settings_mode_chk" CHECK ("user_book_read_aloud_sync_settings"."mode" in ('auto', 'disabled'))
);

CREATE TABLE "user_book_status" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "status" varchar(20) DEFAULT 'unread' NOT NULL,
    "source" varchar(10) DEFAULT 'auto' NOT NULL,
    "started_at" timestamp with time zone,
    "finished_at" timestamp with time zone,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_book_status_user_id_book_id_pk" PRIMARY KEY ("user_id", "book_id"),
    CONSTRAINT "user_book_status_status_chk" CHECK ("user_book_status"."status" in ('unread', 'want_to_read', 'reading', 'on_hold', 'rereading', 'read', 'skimmed', 'abandoned')),
    CONSTRAINT "user_book_status_source_chk" CHECK ("user_book_status"."source" in ('auto', 'manual')),
    CONSTRAINT "user_book_status_finished_after_started_chk" CHECK ("user_book_status"."finished_at" is null or "user_book_status"."started_at" is null or "user_book_status"."finished_at" >= "user_book_status"."started_at")
);

CREATE TABLE "user_reading_daily_stats" (
    "user_id" integer NOT NULL,
    "library_id" integer NOT NULL,
    "day" date NOT NULL,
    "reading_seconds" integer DEFAULT 0 NOT NULL,
    "progress_delta" real DEFAULT 0 NOT NULL,
    "sessions_count" integer DEFAULT 0 NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_reading_daily_stats_user_id_library_id_day_pk" PRIMARY KEY ("user_id", "library_id", "day"),
    CONSTRAINT "user_reading_daily_stats_reading_seconds_nonnegative_chk" CHECK ("user_reading_daily_stats"."reading_seconds" >= 0),
    CONSTRAINT "user_reading_daily_stats_sessions_count_nonnegative_chk" CHECK ("user_reading_daily_stats"."sessions_count" >= 0)
);

CREATE TABLE "oidc_group_mappings" (
    "id" serial PRIMARY KEY NOT NULL,
    "provider_id" integer NOT NULL,
    "oidc_group_claim" text NOT NULL,
    "permission_name" varchar(100),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "oidc_identities" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "provider_id" integer NOT NULL,
    "oidc_subject" text NOT NULL,
    "oidc_issuer" text NOT NULL,
    "linked_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "oidc_permission_grants" (
    "user_id" integer NOT NULL,
    "provider_id" integer NOT NULL,
    "permission_name" varchar(100) NOT NULL,
    CONSTRAINT "oidc_permission_grants_user_id_provider_id_permission_name_pk" PRIMARY KEY ("user_id", "provider_id", "permission_name")
);

CREATE TABLE "oidc_providers" (
    "id" serial PRIMARY KEY NOT NULL,
    "slug" varchar(100) NOT NULL,
    "display_name" varchar(255) NOT NULL,
    "enabled" boolean DEFAULT false NOT NULL,
    "issuer_uri" text NOT NULL,
    "client_id" text NOT NULL,
    "client_secret" text,
    "scopes" text DEFAULT 'openid profile email' NOT NULL,
    "icon_url" text,
    "claim_mapping" jsonb DEFAULT '{"username":"preferred_username","name":"name","email":"email","groups":"groups"}'::jsonb NOT NULL,
    "auto_provision" jsonb DEFAULT '{"enabled":false,"allowLocalLinking":false,"defaultPermissionNames":[]}'::jsonb NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "oidc_providers_slug_unique" UNIQUE ("slug"),
    CONSTRAINT "oidc_providers_issuer_uri_unique" UNIQUE ("issuer_uri")
);

CREATE TABLE "oidc_sessions" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "session_id" integer,
    "provider_id" integer,
    "oidc_subject" text NOT NULL,
    "oidc_issuer" text NOT NULL,
    "oidc_session_id" text,
    "id_token_hint" text,
    "idp_refresh_token" text,
    "revoked" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "expires_at" timestamp with time zone NOT NULL
);

CREATE TABLE "oidc_states" (
    "state" text PRIMARY KEY NOT NULL,
    "provider_id" integer NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "meta" text
);

CREATE TABLE "oidc_used_jtis" (
    "jti" text PRIMARY KEY NOT NULL,
    "expires_at" timestamp with time zone NOT NULL
);

CREATE TABLE "opds_users" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "username" varchar(100) NOT NULL,
    "password_hash" varchar(255) NOT NULL,
    "read_aloud_delivery" varchar(20),
    "sort_order" "public"."opds_sort_order" DEFAULT 'recent' NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "opds_users_username_unique" UNIQUE ("username")
);

CREATE TABLE "kobo_annotation_serves" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "etag" text NOT NULL,
    "plan" jsonb NOT NULL,
    "served_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "kobo_book_entitlements" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "entitlement_id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "cover_image_id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "needs_legacy_numeric_removal" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_book_entitlements_user_book_unique" UNIQUE ("user_id", "book_id"),
    CONSTRAINT "kobo_book_entitlements_user_entitlement_unique" UNIQUE ("user_id", "entitlement_id"),
    CONSTRAINT "kobo_book_entitlements_user_cover_unique" UNIQUE ("user_id", "cover_image_id")
);

CREATE TABLE "kobo_bookmark_links" (
    "id" serial PRIMARY KEY NOT NULL,
    "bookmark_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "external_key" varchar(64) NOT NULL,
    "location" jsonb NOT NULL,
    "applied_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "kobo_device_deliveries" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "source_file_id" integer,
    "metadata" jsonb NOT NULL,
    "options" jsonb NOT NULL,
    "state" varchar(32) DEFAULT 'offered' NOT NULL,
    "previous_id" uuid,
    "current" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "kobo_device_entitlement_tombstones" (
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "entitlement_id" uuid NOT NULL,
    "legacy_numeric_removal" boolean DEFAULT false NOT NULL,
    CONSTRAINT "kobo_device_entitlement_tombstones_device_id_entitlement_id_pk" PRIMARY KEY ("device_id", "entitlement_id")
);

CREATE TABLE "kobo_device_reading_states" (
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "entitlement_id" varchar(255) NOT NULL,
    "delivery_id" uuid,
    "created_at_kobo" varchar(50),
    "last_modified_kobo" varchar(50),
    "priority_timestamp" varchar(50),
    "current_bookmark" jsonb,
    "statistics" jsonb,
    "status_info" jsonb,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_device_reading_states_user_id_device_id_book_id_pk" PRIMARY KEY ("user_id", "device_id", "book_id")
);

CREATE TABLE "kobo_devices" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "name" varchar(255) NOT NULL,
    "token" varchar(64) NOT NULL,
    "client_device_id" varchar(128),
    "last_seen_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_devices_token_unique" UNIQUE ("token"),
    CONSTRAINT "kobo_devices_client_device_id_unique" UNIQUE ("client_device_id"),
    CONSTRAINT "kobo_devices_id_user_id_unique" UNIQUE ("id", "user_id")
);

CREATE TABLE "kobo_entitlement_tombstones" (
    "user_id" integer NOT NULL,
    "entitlement_id" uuid NOT NULL,
    "legacy_book_id" integer,
    "removed_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_entitlement_tombstones_user_id_entitlement_id_pk" PRIMARY KEY ("user_id", "entitlement_id")
);

CREATE TABLE "kobo_known_positions" (
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "location_source" varchar(4096) NOT NULL,
    "location_value" varchar(255) NOT NULL,
    "position_set_at" timestamp with time zone NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_known_positions_user_id_device_id_book_id_pk" PRIMARY KEY ("user_id", "device_id", "book_id")
);

CREATE TABLE "kobo_library_snapshots" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "legacy_device_cutoff_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_library_snapshots_user_id_unique" UNIQUE ("user_id")
);

CREATE TABLE "kobo_snapshot_books" (
    "snapshot_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "synced" boolean DEFAULT false NOT NULL,
    "pending_delete" boolean DEFAULT false NOT NULL,
    "is_new" boolean DEFAULT true NOT NULL,
    "removed_by_device" boolean DEFAULT false NOT NULL,
    "file_hash" varchar(64),
    "delivery_hash" varchar(64),
    "metadata_hash" varchar(64),
    CONSTRAINT "kobo_snapshot_books_snapshot_id_book_id_pk" PRIMARY KEY ("snapshot_id", "book_id")
);

CREATE TABLE "kobo_device_library_snapshots" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_device_library_snapshots_device_id_unique" UNIQUE ("device_id")
);

CREATE TABLE "kobo_reading_states" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "entitlement_id" varchar(255) NOT NULL,
    "created_at_kobo" varchar(50),
    "last_modified_kobo" varchar(50),
    "priority_timestamp" varchar(50),
    "current_bookmark" jsonb,
    "statistics" jsonb,
    "status_info" jsonb,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_reading_states_user_id_book_id_unique" UNIQUE ("user_id", "book_id")
);

CREATE TABLE "kobo_device_snapshot_books" (
    "snapshot_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "delivery_retry_at" timestamp with time zone,
    "delivery_failure_code" varchar(64),
    "synced" boolean DEFAULT false NOT NULL,
    "pending_delete" boolean DEFAULT false NOT NULL,
    "is_new" boolean DEFAULT true NOT NULL,
    "removed_by_device" boolean DEFAULT false NOT NULL,
    "needs_legacy_numeric_removal" boolean DEFAULT false NOT NULL,
    "file_hash" varchar(64),
    "delivery_hash" varchar(64),
    "metadata_hash" varchar(64),
    "cover_image_id" varchar(128),
    CONSTRAINT "kobo_device_snapshot_books_snapshot_id_book_id_pk" PRIMARY KEY ("snapshot_id", "book_id")
);

CREATE TABLE "kobo_sync_history" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" integer,
    "event" varchar(32) NOT NULL,
    "status" varchar(16) NOT NULL,
    "counts" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "duration_ms" integer NOT NULL,
    "error_class" varchar(128),
    "error" varchar(500),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_sync_history_event_chk" CHECK ("kobo_sync_history"."event" in ('library_sync', 'book_download', 'progress_update', 'annotations_pull', 'annotations_push')),
    CONSTRAINT "kobo_sync_history_status_chk" CHECK ("kobo_sync_history"."status" in ('success', 'failed')),
    CONSTRAINT "kobo_sync_history_duration_nonnegative_chk" CHECK ("kobo_sync_history"."duration_ms" >= 0)
);

CREATE TABLE "kobo_sync_settings" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "reading_threshold" real DEFAULT 1 NOT NULL,
    "finished_threshold" real DEFAULT 99 NOT NULL,
    "convert_to_kepub" boolean DEFAULT true NOT NULL,
    "force_enable_hyphenation" boolean DEFAULT false NOT NULL,
    "kepub_conversion_limit_mb" integer DEFAULT 100 NOT NULL,
    "two_way_progress_sync" boolean DEFAULT false NOT NULL,
    "sync_bookorbit_annotations_to_kobo" boolean DEFAULT false NOT NULL,
    "read_aloud_delivery" varchar(20),
    "store_sync" boolean DEFAULT false NOT NULL,
    "full_size_covers" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "kobo_sync_settings_user_id_unique" UNIQUE ("user_id"),
    CONSTRAINT "kobo_sync_settings_reading_threshold_range_chk" CHECK ("kobo_sync_settings"."reading_threshold" >= 0 and "kobo_sync_settings"."reading_threshold" <= 100),
    CONSTRAINT "kobo_sync_settings_finished_threshold_range_chk" CHECK ("kobo_sync_settings"."finished_threshold" >= 0 and "kobo_sync_settings"."finished_threshold" <= 100),
    CONSTRAINT "kobo_sync_settings_conversion_limit_nonnegative_chk" CHECK ("kobo_sync_settings"."kepub_conversion_limit_mb" >= 0)
);

CREATE TABLE "book_dock_files" (
    "id" serial PRIMARY KEY NOT NULL,
    "file_name" varchar(500) NOT NULL,
    "absolute_path" text NOT NULL,
    "file_size" bigint,
    "format" varchar(20),
    "unit_directory" text,
    "status" varchar(20) DEFAULT 'pending' NOT NULL,
    "embedded_metadata" jsonb,
    "selected_metadata" jsonb,
    "fetched_metadata" jsonb,
    "cover_path" text,
    "target_library_id" integer,
    "target_folder_id" integer,
    "confidence" integer,
    "fetched_metadata_sources" jsonb,
    "error_message" text,
    "metadata_edited_at" timestamp with time zone,
    "uploaded_by" integer,
    "auto_finalize_suppressed" boolean DEFAULT false NOT NULL,
    "dock_id" integer,
    "former_library_name" varchar(255),
    "hold_reason" varchar(40),
    "hold_detail" jsonb,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_dock_files_absolute_path_unique" UNIQUE ("absolute_path"),
    CONSTRAINT "book_dock_files_unit_directory_unique" UNIQUE ("unit_directory"),
    CONSTRAINT "book_dock_files_status_chk" CHECK ("book_dock_files"."status" in ('pending', 'extracting', 'fetching', 'ready', 'error')),
    CONSTRAINT "book_dock_files_hold_reason_chk" CHECK ("book_dock_files"."hold_reason" is null or "book_dock_files"."hold_reason" in ('low_confidence', 'no_destination', 'no_folder', 'not_allowed_in_library', 'duplicate', 'destination_conflict', 'unsupported_layout', 'waiting_for_manager')),
    CONSTRAINT "book_dock_files_confidence_range_chk" CHECK ("book_dock_files"."confidence" is null or ("book_dock_files"."confidence" >= 0 and "book_dock_files"."confidence" <= 100))
);

CREATE TABLE "book_dock_kept_files" (
    "id" serial PRIMARY KEY NOT NULL,
    "absolute_path" text NOT NULL,
    "file_size" bigint NOT NULL,
    "mtime_ms" bigint NOT NULL,
    "dock_id" integer,
    "book_id" integer,
    "ignored" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_dock_kept_files_absolute_path_unique" UNIQUE ("absolute_path")
);

CREATE TABLE "book_dock_unit_files" (
    "id" serial PRIMARY KEY NOT NULL,
    "dock_file_id" integer NOT NULL,
    "absolute_path" text NOT NULL,
    "file_name" varchar(500) NOT NULL,
    "file_size" bigint,
    "format" varchar(20),
    "role" varchar(20) DEFAULT 'content' NOT NULL,
    "sort_order" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_dock_unit_files_absolute_path_unique" UNIQUE ("absolute_path"),
    CONSTRAINT "book_dock_unit_files_role_chk" CHECK ("book_dock_unit_files"."role" in ('content', 'cover', 'metadata', 'supplement'))
);

CREATE TABLE "book_request_dedupe_aliases" (
    "request_id" integer NOT NULL,
    "dedupe_key" varchar(500) NOT NULL,
    CONSTRAINT "book_request_dedupe_aliases_request_id_dedupe_key_pk" PRIMARY KEY ("request_id", "dedupe_key")
);

CREATE TABLE "book_request_dismissals" (
    "request_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_request_dismissals_request_id_user_id_pk" PRIMARY KEY ("request_id", "user_id")
);

CREATE TABLE "book_request_subscribers" (
    "request_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_request_subscribers_request_id_user_id_pk" PRIMARY KEY ("request_id", "user_id")
);

CREATE TABLE "book_requests" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "media_kind" "public"."book_request_media_kind" NOT NULL,
    "status" varchar(20) DEFAULT 'pending' NOT NULL,
    "title" varchar(500) NOT NULL,
    "subtitle" varchar(500),
    "authors" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "series_name" varchar(500),
    "series_index" integer,
    "isbn10" varchar(20),
    "isbn13" varchar(20),
    "published_year" integer,
    "language" varchar(20),
    "cover_url" text,
    "provider_key" varchar(50),
    "provider_id" varchar(255),
    "metadata_sources" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "preferred_formats" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "note" text,
    "target_library_id" integer,
    "target_folder_id" integer,
    "created_by_user_id" integer,
    "decided_by_user_id" integer,
    "decided_at" timestamp with time zone,
    "decision_note" text,
    "matched_book_id" integer,
    "book_dock_file_id" integer,
    "status_reason" text,
    "failure_code" varchar(50),
    "failure_meta" jsonb,
    "self_serve" boolean DEFAULT false NOT NULL,
    "fulfiller_user_id" integer,
    "companion_request_id" integer,
    "target_book_id" integer,
    "dedupe_key" varchar(500) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_requests_status_chk" CHECK ("book_requests"."status" in ('pending', 'approved', 'rejected', 'cancelled', 'searching', 'grabbed', 'downloading', 'importing', 'needs_review', 'available', 'failed')),
    CONSTRAINT "book_requests_series_index_nonnegative_chk" CHECK ("book_requests"."series_index" is null or "book_requests"."series_index" >= 0)
);

CREATE TABLE "book_request_downloads" (
    "id" serial PRIMARY KEY NOT NULL,
    "request_id" integer NOT NULL,
    "download_client_id" integer,
    "indexer_id" integer,
    "source" varchar(20) NOT NULL,
    "automated" boolean DEFAULT false NOT NULL,
    "uploaded_by_user_id" integer,
    "release_title" varchar(500) NOT NULL,
    "release_guid" text,
    "release_size_bytes" bigint,
    "release_seeders" integer,
    "release_format" varchar(20),
    "freeleech" boolean DEFAULT false NOT NULL,
    "release_info_url" text,
    "hold_for_review" boolean DEFAULT false NOT NULL,
    "client_key" varchar(64),
    "status" varchar(20) DEFAULT 'queued' NOT NULL,
    "progress_percent" integer DEFAULT 0 NOT NULL,
    "downloaded_bytes" bigint DEFAULT 0 NOT NULL,
    "total_bytes" bigint,
    "direct_url" text,
    "direct_file_name" varchar(500),
    "direct_etag" varchar(1024),
    "direct_last_modified" varchar(200),
    "content_path" text,
    "local_path" text,
    "book_dock_file_id" integer,
    "release_units" jsonb,
    "error_message" text,
    "failure_code" varchar(30),
    "grabbed_at" timestamp with time zone,
    "last_progress_at" timestamp with time zone,
    "completed_at" timestamp with time zone,
    "imported_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_request_downloads_source_chk" CHECK ("book_request_downloads"."source" in ('magnet', 'torrent_file', 'direct_url', 'nzb_file', 'upload')),
    CONSTRAINT "book_request_downloads_status_chk" CHECK ("book_request_downloads"."status" in ('queued', 'downloading', 'completed', 'importing', 'needs_review', 'imported', 'failed')),
    CONSTRAINT "book_request_downloads_progress_range_chk" CHECK ("book_request_downloads"."progress_percent" >= 0 and "book_request_downloads"."progress_percent" <= 100)
);

CREATE TABLE "book_request_upload_files" (
    "id" serial PRIMARY KEY NOT NULL,
    "download_id" integer NOT NULL,
    "path" varchar(1024) NOT NULL,
    "size_bytes" bigint NOT NULL,
    "received_bytes" bigint DEFAULT 0 NOT NULL,
    "status" varchar(20) DEFAULT 'pending' NOT NULL,
    "received_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_request_upload_files_status_chk" CHECK ("book_request_upload_files"."status" in ('pending', 'received')),
    CONSTRAINT "book_request_upload_files_size_positive_chk" CHECK ("book_request_upload_files"."size_bytes" > 0),
    CONSTRAINT "book_request_upload_files_received_range_chk" CHECK ("book_request_upload_files"."received_bytes" >= 0 and "book_request_upload_files"."received_bytes" <= "book_request_upload_files"."size_bytes")
);

CREATE TABLE "download_client_path_mappings" (
    "id" serial PRIMARY KEY NOT NULL,
    "download_client_id" integer NOT NULL,
    "remote_path" varchar(4096) NOT NULL,
    "local_path" varchar(4096) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "download_clients" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(100) NOT NULL,
    "color" varchar(16),
    "adapter_type" varchar(30) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "priority" integer DEFAULT 1 NOT NULL,
    "base_url" text NOT NULL,
    "username" varchar(255),
    "credentials_enc" text,
    "category" varchar(100) DEFAULT 'bookorbit' NOT NULL,
    "audiobook_category" varchar(100),
    "comic_category" varchar(100),
    "use_hardlinks" boolean DEFAULT true NOT NULL,
    "remove_completed_downloads" boolean DEFAULT false NOT NULL,
    "allow_private_address" boolean DEFAULT true NOT NULL,
    "settings" jsonb,
    "last_tested_at" timestamp with time zone,
    "last_test_ok" boolean,
    "last_error_message" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "download_clients_adapter_type_chk" CHECK ("download_clients"."adapter_type" in ('qbittorrent', 'transmission', 'deluge', 'rtorrent', 'nzbget', 'sabnzbd', 'torbox')),
    CONSTRAINT "download_clients_priority_range_chk" CHECK ("download_clients"."priority" >= 1 and "download_clients"."priority" <= 100)
);

CREATE TABLE "request_indexers" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(100) NOT NULL,
    "color" varchar(16),
    "adapter_type" varchar(30) NOT NULL,
    "manager_id" integer,
    "manager_external_id" varchar(100),
    "manager_available" boolean DEFAULT true NOT NULL,
    "manager_last_seen_at" timestamp with time zone,
    "manager_metadata" jsonb,
    "enabled" boolean DEFAULT true NOT NULL,
    "base_url" text NOT NULL,
    "credentials_enc" text,
    "allow_private_address" boolean DEFAULT false NOT NULL,
    "apply_tracker_seed_goals" boolean DEFAULT true NOT NULL,
    "seed_ratio_goal" double precision,
    "seed_time_minutes" integer,
    "categories" jsonb,
    "disabled_media_kinds" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "isbn_search_disabled" boolean DEFAULT false NOT NULL,
    "settings" jsonb,
    "network_profile" jsonb,
    "last_tested_at" timestamp with time zone,
    "last_test_ok" boolean,
    "last_error_message" text,
    "last_search_at" timestamp with time zone,
    "last_search_ok" boolean,
    "last_search_error" text,
    "search_failure_streak" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "request_indexers_adapter_type_chk" CHECK ("request_indexers"."adapter_type" ~ '^[a-z0-9][a-z0-9-]{0,29}$'),
    CONSTRAINT "request_indexers_manager_fields_chk" CHECK (("request_indexers"."manager_id" is null and "request_indexers"."manager_external_id" is null and "request_indexers"."manager_metadata" is null) or ("request_indexers"."manager_id" is not null and "request_indexers"."manager_external_id" is not null and "request_indexers"."manager_metadata" is not null and "request_indexers"."credentials_enc" is null and "request_indexers"."adapter_type" in ('torznab', 'newznab'))),
    CONSTRAINT "request_indexers_seed_ratio_goal_chk" CHECK ("request_indexers"."seed_ratio_goal" is null or ("request_indexers"."seed_ratio_goal" > 0 and "request_indexers"."seed_ratio_goal" < 'Infinity'::double precision)),
    CONSTRAINT "request_indexers_seed_time_minutes_chk" CHECK ("request_indexers"."seed_time_minutes" is null or "request_indexers"."seed_time_minutes" > 0)
);

CREATE TABLE "request_indexer_managers" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(100) NOT NULL,
    "color" varchar(16),
    "type" varchar(30) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "base_url" text NOT NULL,
    "credentials_enc" text NOT NULL,
    "allow_private_address" boolean DEFAULT false NOT NULL,
    "sync_new_indexers" boolean DEFAULT true NOT NULL,
    "per_indexer_timeout_seconds" integer DEFAULT 20 NOT NULL,
    "overall_search_budget_seconds" integer DEFAULT 60 NOT NULL,
    "auto_expand_categories" boolean DEFAULT false NOT NULL,
    "inherit_seed_limits" boolean DEFAULT true NOT NULL,
    "network_profile" jsonb,
    "version" varchar(100),
    "last_tested_at" timestamp with time zone,
    "last_test_ok" boolean,
    "last_error_message" text,
    "last_synced_at" timestamp with time zone,
    "last_sync_ok" boolean,
    "last_sync_error" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "request_indexer_managers_type_chk" CHECK ("request_indexer_managers"."type" in ('prowlarr')),
    CONSTRAINT "request_indexer_managers_timeout_chk" CHECK ("request_indexer_managers"."per_indexer_timeout_seconds" between 5 and 180),
    CONSTRAINT "request_indexer_managers_budget_chk" CHECK ("request_indexer_managers"."overall_search_budget_seconds" between 5 and 300)
);

CREATE TABLE "file_write_log" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_id" integer NOT NULL,
    "book_file_id" integer,
    "user_id" integer,
    "format" varchar(20) NOT NULL,
    "status" varchar(10) NOT NULL,
    "fields_written" jsonb,
    "error_message" text,
    "duration_ms" integer,
    "triggered_by" varchar(10) NOT NULL,
    "written_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "file_write_log_status_chk" CHECK ("file_write_log"."status" in ('success', 'skipped', 'failed')),
    CONSTRAINT "file_write_log_triggered_by_chk" CHECK ("file_write_log"."triggered_by" in ('auto', 'sync')),
    CONSTRAINT "file_write_log_duration_ms_nonnegative_chk" CHECK ("file_write_log"."duration_ms" is null or "file_write_log"."duration_ms" >= 0)
);

CREATE TABLE "email_templates" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer,
    "name" varchar(255) NOT NULL,
    "subject" text NOT NULL,
    "body_text" text NOT NULL,
    "is_default" boolean DEFAULT false NOT NULL,
    "is_system" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_templates_user_id_name_unique" UNIQUE ("user_id", "name")
);

CREATE TABLE "email_providers" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer,
    "name" varchar(255) NOT NULL,
    "host" varchar(255) NOT NULL,
    "port" integer NOT NULL,
    "username" varchar(255),
    "password_enc" text,
    "from_name" varchar(255),
    "from_address" varchar(255),
    "auth" boolean DEFAULT true NOT NULL,
    "ssl" boolean DEFAULT false NOT NULL,
    "start_tls" boolean DEFAULT true NOT NULL,
    "is_default" boolean DEFAULT false NOT NULL,
    "is_shared" boolean DEFAULT false NOT NULL,
    "is_system_provider" boolean DEFAULT false NOT NULL,
    "tls_reject_unauthorized" boolean DEFAULT true NOT NULL,
    "last_tested_at" timestamp with time zone,
    "last_test_ok" boolean,
    "last_test_error" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_providers_user_id_name_unique" UNIQUE ("user_id", "name"),
    CONSTRAINT "email_providers_id_user_id_unique" UNIQUE ("id", "user_id"),
    CONSTRAINT "email_providers_port_range_chk" CHECK ("email_providers"."port" >= 1 and "email_providers"."port" <= 65535)
);

CREATE TABLE "email_recipient_group_members" (
    "user_id" integer NOT NULL,
    "group_id" integer NOT NULL,
    "recipient_id" integer NOT NULL,
    CONSTRAINT "email_recipient_group_members_group_id_recipient_id_pk" PRIMARY KEY ("group_id", "recipient_id")
);

CREATE TABLE "email_recipient_groups" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "name" varchar(255) NOT NULL,
    "default_template_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_recipient_groups_user_id_name_unique" UNIQUE ("user_id", "name"),
    CONSTRAINT "email_recipient_groups_id_user_id_unique" UNIQUE ("id", "user_id")
);

CREATE TABLE "email_recipients" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "name" varchar(255) NOT NULL,
    "email" varchar(255) NOT NULL,
    "is_default" boolean DEFAULT false NOT NULL,
    "device_type" varchar(20),
    "read_aloud_delivery" varchar(20),
    "preferred_format" varchar(20),
    "default_template_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_recipients_user_id_email_unique" UNIQUE ("user_id", "email"),
    CONSTRAINT "email_recipients_id_user_id_unique" UNIQUE ("id", "user_id"),
    CONSTRAINT "email_recipients_device_type_chk" CHECK ("email_recipients"."device_type" is null or "email_recipients"."device_type" in ('kindle', 'kobo', 'other')),
    CONSTRAINT "email_recipients_preferred_format_chk" CHECK ("email_recipients"."preferred_format" is null or "email_recipients"."preferred_format" in ('epub', 'pdf', 'mobi', 'azw3', 'cbz', 'cbr', 'djvu'))
);

CREATE TABLE "email_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "default_provider_id" integer,
    "default_recipient_id" integer,
    "default_template_id" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_preferences_user_id_unique" UNIQUE ("user_id")
);

CREATE TABLE "email_send_log" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer,
    "book_file_id" integer,
    "provider_id" integer,
    "template_id" integer,
    "to_email" varchar(255) NOT NULL,
    "to_name" varchar(255),
    "delivery_policy" varchar(20),
    "source_revision" varchar(64),
    "artifact_id" varchar(64),
    "delivery_metadata" jsonb,
    "actual_variant" varchar(20),
    "device_type" varchar(20),
    "recipient_id" integer,
    "failure_code" varchar(64),
    "dispatch_phase" varchar(32),
    "subject" text,
    "status" varchar(20) DEFAULT 'pending' NOT NULL,
    "attempt_count" integer DEFAULT 0 NOT NULL,
    "next_retry_at" timestamp with time zone,
    "error_message" text,
    "sent_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "email_send_log_status_chk" CHECK ("email_send_log"."status" in ('pending', 'sent', 'failed')),
    CONSTRAINT "email_send_log_attempt_count_nonnegative_chk" CHECK ("email_send_log"."attempt_count" >= 0),
    CONSTRAINT "email_send_log_sent_after_created_chk" CHECK ("email_send_log"."sent_at" is null or "email_send_log"."sent_at" >= "email_send_log"."created_at")
);

CREATE TABLE "notifications" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "type" varchar(50) NOT NULL,
    "title" varchar(255) NOT NULL,
    "message" text,
    "action_url" varchar(2048),
    "meta" jsonb,
    "read" boolean DEFAULT false NOT NULL,
    "group_key" varchar(255),
    "count" integer DEFAULT 1 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "dismissed_duplicate_pairs" (
    "id" serial PRIMARY KEY NOT NULL,
    "entity_type" varchar(50) NOT NULL,
    "entity_id_a" integer NOT NULL,
    "entity_id_b" integer NOT NULL,
    "reason" text,
    "dismissed_by" integer NOT NULL,
    "dismissed_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "dismissed_duplicate_pairs_unique" UNIQUE ("entity_type", "entity_id_a", "entity_id_b")
);

CREATE TABLE "dismissed_inline_duplicate_pairs" (
    "id" serial PRIMARY KEY NOT NULL,
    "entity_type" varchar(50) NOT NULL,
    "value_a" varchar(500) NOT NULL,
    "value_b" varchar(500) NOT NULL,
    "reason" text,
    "dismissed_by" integer NOT NULL,
    "dismissed_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "dismissed_inline_duplicate_pairs_unique" UNIQUE ("entity_type", "value_a", "value_b")
);

CREATE TABLE "entity_duplicate_candidates" (
    "id" serial PRIMARY KEY NOT NULL,
    "entity_type" varchar(50) NOT NULL,
    "entity_id_a" integer NOT NULL,
    "entity_id_b" integer NOT NULL,
    "sim_score" real NOT NULL,
    "computed_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "entity_duplicate_candidates_unique" UNIQUE ("entity_type", "entity_id_a", "entity_id_b")
);

CREATE TABLE "entity_duplicate_scan_status" (
    "entity_type" varchar(50) PRIMARY KEY NOT NULL,
    "is_computing" boolean DEFAULT false NOT NULL,
    "computed_at" timestamp with time zone,
    "total_pairs" integer,
    "threshold" real,
    "processed_count" integer,
    "total_count" integer,
    "error_message" text
);

CREATE TABLE "server_fonts" (
    "id" serial PRIMARY KEY NOT NULL,
    "uploaded_by" integer,
    "family_name" varchar(200) NOT NULL,
    "original_file_name" varchar(500) NOT NULL,
    "stored_file_name" varchar(500) NOT NULL,
    "format" varchar(10) NOT NULL,
    "weight" integer DEFAULT 400 NOT NULL,
    "style" varchar(10) DEFAULT 'normal' NOT NULL,
    "weight_min" integer,
    "weight_max" integer,
    "instances" jsonb,
    "file_size" integer NOT NULL,
    "file_hash" varchar(64) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "server_fonts_format_chk" CHECK ("server_fonts"."format" in ('ttf', 'otf', 'woff', 'woff2')),
    CONSTRAINT "server_fonts_weight_chk" CHECK ("server_fonts"."weight" >= 1 and "server_fonts"."weight" <= 1000),
    CONSTRAINT "server_fonts_style_chk" CHECK ("server_fonts"."style" in ('normal', 'italic')),
    CONSTRAINT "server_fonts_weight_range_chk" CHECK (("server_fonts"."weight_min" is null) = ("server_fonts"."weight_max" is null) and ("server_fonts"."weight_min" is null or ("server_fonts"."weight_min" >= 1 and "server_fonts"."weight_max" <= 1000 and "server_fonts"."weight_min" < "server_fonts"."weight_max")))
);

CREATE TABLE "user_fonts" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "family_name" varchar(200) NOT NULL,
    "original_file_name" varchar(500) NOT NULL,
    "stored_file_name" varchar(500) NOT NULL,
    "format" varchar(10) NOT NULL,
    "weight" integer DEFAULT 400 NOT NULL,
    "style" varchar(10) DEFAULT 'normal' NOT NULL,
    "weight_min" integer,
    "weight_max" integer,
    "instances" jsonb,
    "file_size" integer NOT NULL,
    "file_hash" varchar(64) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_fonts_format_chk" CHECK ("user_fonts"."format" in ('ttf', 'otf', 'woff', 'woff2')),
    CONSTRAINT "user_fonts_weight_chk" CHECK ("user_fonts"."weight" >= 1 and "user_fonts"."weight" <= 1000),
    CONSTRAINT "user_fonts_style_chk" CHECK ("user_fonts"."style" in ('normal', 'italic')),
    CONSTRAINT "user_fonts_weight_range_chk" CHECK (("user_fonts"."weight_min" is null) = ("user_fonts"."weight_max" is null) and ("user_fonts"."weight_min" is null or ("user_fonts"."weight_min" >= 1 and "user_fonts"."weight_max" <= 1000 and "user_fonts"."weight_min" < "user_fonts"."weight_max")))
);

CREATE TABLE "book_file_chapters" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_file_id" integer NOT NULL,
    "chapter_index" integer NOT NULL,
    "title" varchar(500),
    "href" varchar(1000),
    "spine_index" integer,
    "extractor_version" integer DEFAULT 1 NOT NULL
);

CREATE TABLE "book_file_hash_history" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_file_id" integer NOT NULL,
    "file_hash" varchar(32) NOT NULL,
    "reason" varchar(30) NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_file_hash_history_reason_chk" CHECK ("book_file_hash_history"."reason" in ('file_write', 'external_change', 'rescan', 'kobo_download', 'read_aloud_replace'))
);

CREATE TABLE "koreader_book_hash_links" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "hash" varchar(32) NOT NULL,
    "book_file_id" integer NOT NULL,
    "koreader_title" varchar(500),
    "koreader_authors" text,
    "koreader_last_open" bigint,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_book_hash_links_hash_chk" CHECK ("koreader_book_hash_links"."hash" ~ '^[0-9a-f]{32}$')
);

CREATE TABLE "koreader_bookmark_links" (
    "id" serial PRIMARY KEY NOT NULL,
    "bookmark_id" integer NOT NULL,
    "user_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "koreader_key" varchar(32) NOT NULL,
    "device_datetime" varchar(19),
    "applied_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "koreader_device_delivery_settings" (
    "user_id" integer NOT NULL,
    "credential_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "read_aloud_delivery" varchar(20),
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_delivery_settings_user_id_device_id_pk" PRIMARY KEY ("user_id", "device_id"),
    CONSTRAINT "koreader_device_delivery_chk" CHECK ("koreader_device_delivery_settings"."read_aloud_delivery" in ('original', 'audioless_epub'))
);

CREATE TABLE "koreader_device_names" (
    "user_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "name" varchar(100) NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_names_user_id_device_id_pk" PRIMARY KEY ("user_id", "device_id")
);

CREATE TABLE "koreader_device_progress" (
    "id" serial PRIMARY KEY NOT NULL,
    "book_file_id" integer,
    "user_id" integer NOT NULL,
    "device" varchar(100) DEFAULT 'KOReader' NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "percentage" real,
    "progress" text,
    "chapter_index" integer,
    "sync_timestamp" bigint,
    "orphaned" boolean DEFAULT false NOT NULL,
    "orphaned_hash" varchar(64),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_progress_percentage_range_chk" CHECK ("koreader_device_progress"."percentage" is null or ("koreader_device_progress"."percentage" >= 0 and "koreader_device_progress"."percentage" <= 1))
);

CREATE TABLE "koreader_device_retirements" (
    "user_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "retired_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_retirements_user_id_device_id_pk" PRIMARY KEY ("user_id", "device_id")
);

CREATE TABLE "koreader_device_settings" (
    "user_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "file_naming_pattern" text NOT NULL,
    "series_file_naming_pattern" text,
    "standalone_file_naming_pattern" text,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_settings_user_id_device_id_pk" PRIMARY KEY ("user_id", "device_id")
);

CREATE TABLE "koreader_device_sweeps" (
    "user_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "device_model" varchar(100) DEFAULT 'KOReader' NOT NULL,
    "plugin_version" varchar(20),
    "last_sweep_at" timestamp with time zone NOT NULL,
    "last_sweep_books_matched" integer DEFAULT 0 NOT NULL,
    "last_sweep_page_stats" integer DEFAULT 0 NOT NULL,
    "last_sweep_annotations" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_device_sweeps_user_id_device_id_pk" PRIMARY KEY ("user_id", "device_id")
);

CREATE TABLE "koreader_page_stats" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "page" integer NOT NULL,
    "start_time" bigint NOT NULL,
    "duration_seconds" integer NOT NULL,
    "total_pages" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_page_stats_duration_nonnegative_chk" CHECK ("koreader_page_stats"."duration_seconds" >= 0),
    CONSTRAINT "koreader_page_stats_page_nonnegative_chk" CHECK ("koreader_page_stats"."page" >= 0),
    CONSTRAINT "koreader_page_stats_total_pages_positive_chk" CHECK ("koreader_page_stats"."total_pages" > 0),
    CONSTRAINT "koreader_page_stats_start_time_positive_chk" CHECK ("koreader_page_stats"."start_time" > 0)
);

CREATE TABLE "koreader_progress_reset_devices" (
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "converged_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_progress_reset_devices_user_id_book_file_id_device_id_pk" PRIMARY KEY ("user_id", "book_file_id", "device_id")
);

CREATE TABLE "koreader_progress_resets" (
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "reset_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_progress_resets_user_id_book_file_id_pk" PRIMARY KEY ("user_id", "book_file_id")
);

CREATE TABLE "koreader_session_tombstones" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "device_key" varchar(100) NOT NULL,
    "start_time" bigint NOT NULL,
    "end_time" bigint NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_session_tombstones_range_chk" CHECK ("koreader_session_tombstones"."end_time" > "koreader_session_tombstones"."start_time")
);

CREATE TABLE "koreader_unmatched_book_devices" (
    "user_id" integer NOT NULL,
    "hash" varchar(32) NOT NULL,
    "device_id" varchar(100) NOT NULL,
    "last_seen_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_unmatched_book_devices_user_id_hash_device_id_pk" PRIMARY KEY ("user_id", "hash", "device_id"),
    CONSTRAINT "koreader_unmatched_book_devices_hash_chk" CHECK ("koreader_unmatched_book_devices"."hash" ~ '^[0-9a-f]{32}$')
);

CREATE TABLE "koreader_unmatched_books" (
    "user_id" integer NOT NULL,
    "hash" varchar(32) NOT NULL,
    "title" varchar(500),
    "authors" text,
    "last_open" bigint,
    "source" varchar(20) DEFAULT 'statistics' NOT NULL,
    "metadata_ambiguous" boolean DEFAULT false NOT NULL,
    "manual_link_requested" boolean DEFAULT false NOT NULL,
    "first_seen_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_seen_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_unmatched_books_user_id_hash_pk" PRIMARY KEY ("user_id", "hash"),
    CONSTRAINT "koreader_unmatched_books_hash_chk" CHECK ("koreader_unmatched_books"."hash" ~ '^[0-9a-f]{32}$'),
    CONSTRAINT "koreader_unmatched_books_source_chk" CHECK ("koreader_unmatched_books"."source" in ('current_file', 'file', 'statistics'))
);

CREATE TABLE "koreader_user_settings" (
    "user_id" integer PRIMARY KEY NOT NULL,
    "default_file_naming_pattern" text NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "koreader_users" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "username" varchar(100) NOT NULL,
    "password_hash" varchar(255) NOT NULL,
    "password_md5" varchar(32),
    "sync_enabled" boolean DEFAULT true NOT NULL,
    "read_aloud_delivery" varchar(20),
    "hide_audio_only_books" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "koreader_users_delivery_chk" CHECK ("koreader_users"."read_aloud_delivery" in ('original', 'audioless_epub'))
);

CREATE TABLE "achievements" (
    "key" varchar(64) PRIMARY KEY NOT NULL,
    "group_key" varchar(64),
    "tier" integer,
    "category" varchar(20) NOT NULL,
    "name" varchar(100) NOT NULL,
    "description" varchar(500) NOT NULL,
    "icon_name" varchar(50) NOT NULL,
    "rarity" varchar(20) NOT NULL,
    "threshold" integer,
    "hidden" boolean DEFAULT false NOT NULL,
    "sort_order" integer NOT NULL,
    CONSTRAINT "achievements_category_chk" CHECK ("achievements"."category" in ('reading', 'library', 'exploration', 'dedication', 'devices')),
    CONSTRAINT "achievements_rarity_chk" CHECK ("achievements"."rarity" in ('common', 'rare', 'epic', 'legendary')),
    CONSTRAINT "achievements_tier_chk" CHECK ("achievements"."tier" is null or ("achievements"."tier" >= 1 and "achievements"."tier" <= 4))
);

CREATE TABLE "user_achievement_resets" (
    "user_id" integer PRIMARY KEY NOT NULL,
    "count_from" date NOT NULL,
    "generation" integer DEFAULT 1 NOT NULL,
    "reset_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "user_achievement_resets_generation_chk" CHECK ("user_achievement_resets"."generation" >= 1)
);

CREATE TABLE "user_achievements" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "achievement_key" varchar(64) NOT NULL,
    "awarded_at" timestamp with time zone DEFAULT now() NOT NULL,
    "context_json" jsonb,
    "celebration_claim_id" uuid,
    "celebration_claimed_at" timestamp with time zone,
    "celebrated_at" timestamp with time zone
);

CREATE TABLE "hardcover_book_state" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "hardcover_book_id" integer,
    "hardcover_edition_id" integer,
    "hardcover_user_book_id" integer,
    "hardcover_read_id" integer,
    "match_method" varchar(20),
    "match_basis" text,
    "match_error" text,
    "last_synced_at" timestamp with time zone,
    "last_synced_status" varchar(20),
    "last_synced_progress" real,
    "last_synced_rating" real,
    "last_synced_started_at" varchar(10),
    "last_synced_finished_at" varchar(10),
    "sync_error" text,
    "sync_override" varchar(20),
    "sync_excluded" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "hardcover_book_state_user_book_uidx" UNIQUE ("user_id", "book_id")
);

CREATE TABLE "hardcover_user_settings" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "api_token" varchar(2048) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "book_sync_mode" varchar(20) DEFAULT 'all_eligible' NOT NULL,
    "auto_sync_on_status_change" boolean DEFAULT true NOT NULL,
    "auto_sync_on_progress_update" boolean DEFAULT true NOT NULL,
    "auto_sync_on_rating_change" boolean DEFAULT true NOT NULL,
    "privacy_setting_id" integer DEFAULT 3 NOT NULL,
    "excluded_library_ids" integer[] DEFAULT '{}'::integer[] NOT NULL,
    "last_synced_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "hardcover_user_settings_user_id_unique" UNIQUE ("user_id")
);

CREATE TABLE "readwise_user_settings" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "api_token" text,
    "enabled" boolean DEFAULT true NOT NULL,
    "last_synced_annotation_id" integer DEFAULT 0 NOT NULL,
    "disabled_reason" text,
    "last_synced_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "readwise_user_settings_user_id_unique" UNIQUE ("user_id")
);

CREATE TABLE "book_file_audio_timelines" (
    "file_id" integer PRIMARY KEY NOT NULL,
    "size_bytes" bigint NOT NULL,
    "mtime_ms" double precision NOT NULL,
    "total_seconds" double precision,
    "measured_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_file_audio_timelines_total_seconds_nonnegative_chk" CHECK ("book_file_audio_timelines"."total_seconds" is null or "book_file_audio_timelines"."total_seconds" >= 0)
);

CREATE TABLE "read_aloud_job_events" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "job_id" uuid NOT NULL,
    "at" timestamp with time zone DEFAULT now() NOT NULL,
    "level" varchar(5) NOT NULL,
    "stage" varchar(30),
    "code" varchar(60) NOT NULL,
    "message" varchar(500),
    "data" jsonb,
    CONSTRAINT "read_aloud_job_events_level_chk" CHECK ("read_aloud_job_events"."level" in ('info', 'warn', 'error'))
);

CREATE TABLE "read_aloud_job_reports" (
    "job_id" uuid PRIMARY KEY NOT NULL,
    "chapters" jsonb NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "read_aloud_jobs" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "book_id" integer NOT NULL,
    "requested_by_user_id" integer,
    "output_file_id" integer,
    "replace_file_id" integer,
    "status" varchar(30) DEFAULT 'queued' NOT NULL,
    "stage" varchar(30) DEFAULT 'queued' NOT NULL,
    "progress" smallint DEFAULT 0 NOT NULL,
    "stage_current" integer,
    "stage_total" integer,
    "stage_unit" varchar(10),
    "input" jsonb NOT NULL,
    "decisions" jsonb DEFAULT '{"chapters":{},"audio":[]}'::jsonb NOT NULL,
    "resume_from" varchar(30),
    "report" jsonb,
    "audio_source_map" jsonb,
    "warnings" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "coverage" jsonb,
    "error_code" varchar(50),
    "last_error" varchar(2000),
    "device" varchar(20),
    "attempt_count" integer DEFAULT 0 NOT NULL,
    "next_attempt_at" timestamp with time zone DEFAULT now() NOT NULL,
    "lease_until" timestamp with time zone,
    "cancel_requested" boolean DEFAULT false NOT NULL,
    "publish_approved" boolean DEFAULT false NOT NULL,
    "worker_event_seq" integer DEFAULT 0 NOT NULL,
    "priority" integer DEFAULT 0 NOT NULL,
    "user_order" bigserial NOT NULL,
    "paused_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "started_at" timestamp with time zone,
    "completed_at" timestamp with time zone,
    "dismissed_at" timestamp with time zone,
    "expires_at" timestamp with time zone,
    "reminded_at" timestamp with time zone,
    "work_expires_at" timestamp with time zone,
    CONSTRAINT "read_aloud_jobs_status_chk" CHECK ("read_aloud_jobs"."status" in ('queued', 'processing', 'awaiting_review', 'completed', 'completed_with_warnings', 'failed', 'cancelled')),
    CONSTRAINT "read_aloud_jobs_stage_chk" CHECK ("read_aloud_jobs"."stage" in ('queued', 'preparing_audio', 'downloading_model', 'generating_emissions', 'marking_up_ebook', 'aligning', 'validating', 'awaiting_review', 'publishing', 'completed')),
    CONSTRAINT "read_aloud_jobs_stage_unit_chk" CHECK ("read_aloud_jobs"."stage_unit" is null or "read_aloud_jobs"."stage_unit" in ('file', 'track', 'chapter')),
    CONSTRAINT "read_aloud_jobs_progress_chk" CHECK ("read_aloud_jobs"."progress" between 0 and 100),
    CONSTRAINT "read_aloud_jobs_attempt_nonnegative_chk" CHECK ("read_aloud_jobs"."attempt_count" >= 0)
);

CREATE TABLE "storygraph_book_state" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "storygraph_book_id" varchar(64),
    "match_method" varchar(20),
    "match_error" text,
    "last_synced_at" timestamp with time zone,
    "last_synced_status" varchar(20),
    "last_synced_progress" real,
    "sync_error" text,
    "sync_override" varchar(20),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "storygraph_book_state_user_book_uidx" UNIQUE ("user_id", "book_id")
);

CREATE TABLE "storygraph_user_settings" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "session_cookie" varchar(4096) NOT NULL,
    "remember_token" varchar(4096) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "book_sync_mode" varchar(20) DEFAULT 'all_eligible' NOT NULL,
    "auto_sync_on_status_change" boolean DEFAULT true NOT NULL,
    "auto_sync_on_progress_update" boolean DEFAULT true NOT NULL,
    "excluded_library_ids" integer[] DEFAULT '{}'::integer[] NOT NULL,
    "last_synced_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "storygraph_user_settings_user_id_unique" UNIQUE ("user_id")
);

CREATE TABLE "shared_reading_insight_view_sessions" (
    "id" uuid PRIMARY KEY NOT NULL,
    "viewer_user_id" integer NOT NULL,
    "subject_user_id" integer NOT NULL,
    "sharing_level" "public"."reading_insights_sharing_level" NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "user_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "category" text NOT NULL,
    "data" jsonb NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "tts_book_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "provider_id" integer,
    "voice_id" varchar(200),
    "speed" real,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "tts_providers" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(100) NOT NULL,
    "type" varchar(30) NOT NULL,
    "enabled" boolean DEFAULT true NOT NULL,
    "base_url" varchar(500),
    "api_key" varchar(500),
    "default_model" varchar(100),
    "static_voices" jsonb,
    "supports_voice_discovery" boolean DEFAULT true NOT NULL,
    "display_order" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "tts_reading_position" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "cfi" text NOT NULL,
    "chapter_index" integer,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "tts_user_preferences" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "provider_id" integer,
    "voice_id" varchar(200),
    "speed" real DEFAULT 1 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "upload_sessions" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "idempotency_key" varchar(100) NOT NULL,
    "target_kind" varchar(30) NOT NULL,
    "target_library_id" integer,
    "target_folder_id" integer,
    "target_book_id" integer,
    "target_request_file_id" integer,
    "filename" varchar(500) NOT NULL,
    "content_type" varchar(200),
    "size_bytes" bigint NOT NULL,
    "received_bytes" bigint DEFAULT 0 NOT NULL,
    "staging_path" text NOT NULL,
    "status" varchar(20) DEFAULT 'receiving' NOT NULL,
    "expected_sha256" varchar(64),
    "error_code" varchar(80),
    "error_message" text,
    "result_book_id" integer,
    "result_book_dock_file_id" integer,
    "expires_at" timestamp with time zone NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "completed_at" timestamp with time zone,
    CONSTRAINT "upload_sessions_staging_path_unique" UNIQUE ("staging_path"),
    CONSTRAINT "upload_sessions_target_kind_chk" CHECK ("upload_sessions"."target_kind" in ('library', 'existing_book', 'book_dock', 'book_request')),
    CONSTRAINT "upload_sessions_status_chk" CHECK ("upload_sessions"."status" in ('receiving', 'processing', 'completed', 'failed', 'cancelled', 'expired')),
    CONSTRAINT "upload_sessions_size_positive_chk" CHECK ("upload_sessions"."size_bytes" > 0),
    CONSTRAINT "upload_sessions_received_range_chk" CHECK ("upload_sessions"."received_bytes" >= 0 and "upload_sessions"."received_bytes" <= "upload_sessions"."size_bytes")
);

CREATE TABLE "provider_metadata_cache" (
    "id" serial PRIMARY KEY NOT NULL,
    "key_hash" char(64) NOT NULL,
    "namespace" varchar(16) NOT NULL,
    "provider" varchar(64) NOT NULL,
    "operation" varchar(16) NOT NULL,
    "status" varchar(16) NOT NULL,
    "schema_version" integer NOT NULL,
    "provider_version" integer NOT NULL,
    "config_fingerprint" char(16) NOT NULL,
    "max_candidates" integer,
    "covers_validated" boolean DEFAULT false NOT NULL,
    "payload" text NOT NULL,
    "payload_bytes" integer NOT NULL,
    "fetched_at" timestamp with time zone NOT NULL,
    "last_accessed_at" timestamp with time zone NOT NULL,
    "upstream_ms" integer DEFAULT 0 NOT NULL,
    CONSTRAINT "provider_metadata_cache_key_hash_unique" UNIQUE ("key_hash"),
    CONSTRAINT "provider_metadata_cache_namespace_chk" CHECK ("provider_metadata_cache"."namespace" in ('book', 'author')),
    CONSTRAINT "provider_metadata_cache_operation_chk" CHECK ("provider_metadata_cache"."operation" in ('search', 'lookup')),
    CONSTRAINT "provider_metadata_cache_status_chk" CHECK ("provider_metadata_cache"."status" in ('results', 'empty', 'found', 'not_found')),
    CONSTRAINT "provider_metadata_cache_payload_bytes_nonnegative_chk" CHECK ("provider_metadata_cache"."payload_bytes" >= 0)
);

CREATE TABLE "metadata_http_provider_icons" (
    "provider_id" integer PRIMARY KEY NOT NULL,
    "source_url" text NOT NULL,
    "content_type" varchar(32) NOT NULL,
    "hash" varchar(16) NOT NULL,
    "data" bytea NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "metadata_http_providers" (
    "id" serial PRIMARY KEY NOT NULL,
    "key" varchar(32) NOT NULL,
    "base_url" text NOT NULL,
    "authorization_enc" text,
    "enabled" boolean DEFAULT false NOT NULL,
    "allow_private_address" boolean DEFAULT false NOT NULL,
    "timeout_ms" integer DEFAULT 10000 NOT NULL,
    "info" jsonb,
    "info_fetched_at" timestamp with time zone,
    "status" varchar(20) DEFAULT 'ok' NOT NULL,
    "consecutive_failures" integer DEFAULT 0 NOT NULL,
    "last_error" text,
    "created_by" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "metadata_http_providers_timeout_chk" CHECK ("metadata_http_providers"."timeout_ms" >= 2000 and "metadata_http_providers"."timeout_ms" <= 30000),
    CONSTRAINT "metadata_http_providers_status_chk" CHECK ("metadata_http_providers"."status" in ('ok', 'stale', 'unreachable', 'key_changed', 'incompatible')),
    CONSTRAINT "metadata_http_providers_failures_chk" CHECK ("metadata_http_providers"."consecutive_failures" >= 0)
);

CREATE TABLE "delivery_artifacts" (
    "selection_id" varchar(64) PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "book_file_id" integer NOT NULL,
    "scope" varchar(128) NOT NULL,
    "metadata" jsonb NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "delivery_inspections" (
    "book_file_id" integer PRIMARY KEY NOT NULL,
    "source_revision" varchar(64) NOT NULL,
    "detector_version" varchar(40) NOT NULL,
    "state" varchar(24) NOT NULL,
    "retry_at" timestamp with time zone,
    "checked_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "server_identity" (
    "id" integer DEFAULT 1 PRIMARY KEY NOT NULL,
    "instance_id" uuid DEFAULT gen_random_uuid() NOT NULL,
    CONSTRAINT "server_identity_singleton" CHECK ("server_identity"."id" = 1)
);

CREATE TABLE "story_edits" (
    "user_id" integer NOT NULL,
    "book_id" integer NOT NULL,
    "id" uuid NOT NULL,
    "kind" varchar(32) NOT NULL,
    "data" jsonb NOT NULL,
    "position" double precision,
    "client_updated_at" timestamp with time zone NOT NULL,
    "deleted" boolean DEFAULT false NOT NULL,
    "revision" bigserial NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_edits_user_id_book_id_id_pk" PRIMARY KEY ("user_id", "book_id", "id"),
    CONSTRAINT "story_edits_kind_not_empty_chk" CHECK (char_length("story_edits"."kind") >= 1),
    CONSTRAINT "story_edits_data_object_chk" CHECK (jsonb_typeof("story_edits"."data") = 'object'),
    CONSTRAINT "story_edits_position_range_chk" CHECK ("story_edits"."position" is null or ("story_edits"."position" >= 0 and "story_edits"."position" <= 1))
);

CREATE TABLE "ai_answer_cache" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "key_hash" char(64) NOT NULL,
    "feature" varchar(60) NOT NULL,
    "kind" varchar(40) NOT NULL,
    "answer" text NOT NULL,
    "bytes" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_accessed_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE "ai_budget_reservations" (
    "job_id" varchar(64) PRIMARY KEY NOT NULL,
    "feature" varchar(60) NOT NULL,
    "month" varchar(7) NOT NULL,
    "amount_micros" bigint NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "released_at" timestamp with time zone,
    CONSTRAINT "ai_budget_reservations_amount_chk" CHECK ("ai_budget_reservations"."amount_micros" >= 0)
);

CREATE TABLE "ai_connections" (
    "id" serial PRIMARY KEY NOT NULL,
    "name" varchar(80) NOT NULL,
    "api_type" varchar(40) NOT NULL,
    "base_url" text NOT NULL,
    "key_encrypted" text,
    "key_hint" varchar(8),
    "headers" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "headers_encrypted" text,
    "network_profile" jsonb,
    "timeout_ms" integer DEFAULT 120000 NOT NULL,
    "max_parallel" integer DEFAULT 8 NOT NULL,
    "requests_per_minute" integer,
    "last_test" jsonb,
    "failing_since" timestamp with time zone,
    "failing_code" varchar(40),
    "failing_reason" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "ai_connections_timeout_chk" CHECK ("ai_connections"."timeout_ms" between 10000 and 600000),
    CONSTRAINT "ai_connections_parallel_chk" CHECK ("ai_connections"."max_parallel" between 1 and 32),
    CONSTRAINT "ai_connections_rpm_chk" CHECK ("ai_connections"."requests_per_minute" is null or "ai_connections"."requests_per_minute" >= 1)
);

CREATE TABLE "ai_quota_waits" (
    "connection_id" integer NOT NULL,
    "model" varchar(200) NOT NULL,
    "since" timestamp with time zone NOT NULL,
    "until" timestamp with time zone NOT NULL,
    "known" boolean NOT NULL,
    "message" text,
    "checked_at" timestamp with time zone NOT NULL,
    CONSTRAINT "ai_quota_waits_connection_id_model_pk" PRIMARY KEY ("connection_id", "model")
);

CREATE TABLE "ai_usage" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "at" timestamp with time zone DEFAULT now() NOT NULL,
    "month" varchar(7) NOT NULL,
    "feature" varchar(60) NOT NULL,
    "slot" varchar(20) NOT NULL,
    "connection_id" integer,
    "model" varchar(200) NOT NULL,
    "input_tokens" integer DEFAULT 0 NOT NULL,
    "output_tokens" integer DEFAULT 0 NOT NULL,
    "reasoning_tokens" integer DEFAULT 0 NOT NULL,
    "cached_tokens" integer DEFAULT 0 NOT NULL,
    "cost_micros" bigint,
    "duration_ms" integer NOT NULL,
    "outcome" varchar(60) NOT NULL,
    "job_id" varchar(64),
    "attempt" integer DEFAULT 1 NOT NULL,
    "user_id" integer
);

CREATE TABLE "ai_usage_monthly" (
    "id" serial PRIMARY KEY NOT NULL,
    "month" varchar(7) NOT NULL,
    "feature" varchar(60) NOT NULL,
    "slot" varchar(20) NOT NULL,
    "connection_id" integer,
    "model" varchar(200) NOT NULL,
    "requests" integer DEFAULT 0 NOT NULL,
    "errors" integer DEFAULT 0 NOT NULL,
    "input_tokens" bigint DEFAULT 0 NOT NULL,
    "output_tokens" bigint DEFAULT 0 NOT NULL,
    "reasoning_tokens" bigint DEFAULT 0 NOT NULL,
    "cached_tokens" bigint DEFAULT 0 NOT NULL,
    "cost_micros" bigint DEFAULT 0 NOT NULL,
    "unknown_cost_requests" integer DEFAULT 0 NOT NULL
);

CREATE TABLE "ai_artifacts" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "feature" varchar(40) NOT NULL,
    "subject_key" varchar(128) NOT NULL,
    "format" smallint NOT NULL,
    "pipeline" varchar(100) NOT NULL,
    "generation" integer NOT NULL,
    "payload" bytea NOT NULL,
    "sha256" varchar(64) NOT NULL,
    "size" integer NOT NULL,
    "coverage" double precision NOT NULL,
    "models" jsonb,
    "cost_micros" bigint,
    "job_id" uuid,
    "built_at" timestamp with time zone DEFAULT now() NOT NULL,
    "copy_of" varchar(128),
    "origin" jsonb,
    CONSTRAINT "ai_artifacts_copy_chk" CHECK ("ai_artifacts"."copy_of" is null or ("ai_artifacts"."copy_of" <> "ai_artifacts"."subject_key" and "ai_artifacts"."origin" is not null)),
    CONSTRAINT "ai_artifacts_coverage_chk" CHECK ("ai_artifacts"."coverage" >= 0 and "ai_artifacts"."coverage" <= 1)
);

CREATE TABLE "ai_job_events" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "job_id" uuid NOT NULL,
    "at" timestamp with time zone DEFAULT now() NOT NULL,
    "level" varchar(5) NOT NULL,
    "step" varchar(40),
    "code" varchar(60) NOT NULL,
    "data" jsonb,
    CONSTRAINT "ai_job_events_level_chk" CHECK ("ai_job_events"."level" in ('info', 'warn', 'error'))
);

CREATE TABLE "ai_job_steps" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "feature" varchar(40) NOT NULL,
    "subject_key" varchar(128) NOT NULL,
    "step" varchar(40) NOT NULL,
    "unit" varchar(64) NOT NULL,
    "fingerprint" varchar(64) NOT NULL,
    "generation" integer NOT NULL,
    "outcome" varchar(10) DEFAULT 'ok' NOT NULL,
    "skip_reason" varchar(20),
    "result" jsonb,
    "model" varchar(200),
    "tokens" integer DEFAULT 0 NOT NULL,
    "cost_micros" bigint,
    "job_id" uuid,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "used_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "ai_job_steps_outcome_chk" CHECK ("ai_job_steps"."outcome" in ('ok', 'skipped'))
);

CREATE TABLE "ai_jobs" (
    "id" uuid DEFAULT gen_random_uuid() PRIMARY KEY NOT NULL,
    "feature" varchar(40) NOT NULL,
    "kind" varchar(10) NOT NULL,
    "subject_key" varchar(128) NOT NULL,
    "subject_ref" jsonb NOT NULL,
    "pipeline" varchar(40) NOT NULL,
    "generation" integer DEFAULT 1 NOT NULL,
    "status" varchar(12) DEFAULT 'queued' NOT NULL,
    "phase" varchar(40),
    "done" integer DEFAULT 0 NOT NULL,
    "total" integer DEFAULT 0 NOT NULL,
    "reason" varchar(40),
    "requested_by" integer,
    "lease_owner" varchar(64),
    "lease_until" timestamp with time zone,
    "attempts" integer DEFAULT 0 NOT NULL,
    "priority" integer DEFAULT 0 NOT NULL,
    "next_attempt_at" timestamp with time zone DEFAULT now() NOT NULL,
    "models" jsonb,
    "estimate" jsonb,
    "tokens" bigint DEFAULT 0 NOT NULL,
    "cost_micros" bigint,
    "cap_raises" smallint DEFAULT 0 NOT NULL,
    "paused_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "started_at" timestamp with time zone,
    "finished_at" timestamp with time zone,
    "dismissed_at" timestamp with time zone,
    CONSTRAINT "ai_jobs_status_chk" CHECK ("ai_jobs"."status" in ('queued', 'running', 'paused', 'completed', 'failed', 'cancelled')),
    CONSTRAINT "ai_jobs_kind_chk" CHECK ("ai_jobs"."kind" in ('build', 'update', 'rebuild')),
    CONSTRAINT "ai_jobs_counts_chk" CHECK ("ai_jobs"."done" >= 0 and "ai_jobs"."total" >= 0 and "ai_jobs"."attempts" >= 0 and "ai_jobs"."generation" >= 1)
);

CREATE TABLE "ai_step_timings" (
    "id" bigserial PRIMARY KEY NOT NULL,
    "feature" varchar(40) NOT NULL,
    "step" varchar(40) NOT NULL,
    "connection_id" integer NOT NULL,
    "model" varchar(200) NOT NULL,
    "effort" varchar(16),
    "units" integer NOT NULL,
    "lanes" integer NOT NULL,
    "duration_ms" integer NOT NULL,
    "job_id" uuid,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "ai_step_timings_counts_chk" CHECK ("ai_step_timings"."units" > 0 and "ai_step_timings"."lanes" > 0 and "ai_step_timings"."duration_ms" >= 0)
);

CREATE TABLE "book_file_texts" (
    "file_id" integer PRIMARY KEY NOT NULL,
    "size_bytes" bigint,
    "mtime" timestamp with time zone,
    "extraction_version" smallint NOT NULL,
    "outcome" varchar(16) NOT NULL,
    "text_key" varchar(64),
    "previous_key" varchar(64),
    "language" varchar(16),
    "words" integer DEFAULT 0 NOT NULL,
    "sections" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "sketch" bigint[],
    "sketch_version" smallint,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "book_file_texts_outcome_chk" CHECK ("book_file_texts"."outcome" in ('ready', 'unreadable', 'too-large')),
    CONSTRAINT "book_file_texts_ready_key_chk" CHECK ("book_file_texts"."outcome" <> 'ready' or "book_file_texts"."text_key" is not null)
);

CREATE TABLE "story_guide_import_batches" (
    "id" uuid PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "files" integer NOT NULL,
    "received" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "last_file_at" timestamp with time zone DEFAULT now() NOT NULL,
    "finished_at" timestamp with time zone
);

CREATE TABLE "story_guide_imports" (
    "id" serial PRIMARY KEY NOT NULL,
    "user_id" integer NOT NULL,
    "batch_id" uuid,
    "file_name" varchar(255) NOT NULL,
    "file_sha256" varchar(64) NOT NULL,
    "size" integer NOT NULL,
    "file" bytea,
    "hints" jsonb,
    "sketch" bigint[],
    "any_book" boolean DEFAULT false NOT NULL,
    "book_id" integer,
    "file_id" integer,
    "status" varchar(16) NOT NULL,
    "reason" varchar(16),
    "text_key" varchar(64),
    "details" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "attempts" smallint DEFAULT 0 NOT NULL,
    "next_attempt_at" timestamp with time zone,
    "last_error" varchar(200),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_guide_imports_status_chk" CHECK ("story_guide_imports"."status" in ('checking', 'choose', 'attached', 'unchanged', 'kept', 'refused', 'waiting')),
    CONSTRAINT "story_guide_imports_file_chk" CHECK ("story_guide_imports"."status" not in ('checking', 'choose', 'waiting') or "story_guide_imports"."file" is not null)
);

CREATE TABLE "story_guide_matches" (
    "text_key" varchar(64) NOT NULL,
    "source_key" varchar(64) NOT NULL,
    "version" smallint NOT NULL,
    "verdict" varchar(8),
    "reason" varchar(16),
    "located" double precision,
    "covers" double precision,
    "missing" jsonb,
    "choice" varchar(4),
    "chosen_by" integer,
    "carried_sha256" varchar(64),
    "places" bytea,
    "attempts" smallint DEFAULT 0 NOT NULL,
    "next_attempt_at" timestamp with time zone,
    "last_error" varchar(200),
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_guide_matches_text_key_source_key_pk" PRIMARY KEY ("text_key", "source_key"),
    CONSTRAINT "story_guide_matches_self_chk" CHECK ("story_guide_matches"."text_key" <> "story_guide_matches"."source_key"),
    CONSTRAINT "story_guide_matches_verdict_chk" CHECK ("story_guide_matches"."verdict" in ('accept', 'ask', 'refuse')),
    CONSTRAINT "story_guide_matches_choice_chk" CHECK ("story_guide_matches"."choice" in ('use', 'skip'))
);

CREATE TABLE "story_guide_previous" (
    "text_key" varchar(64) PRIMARY KEY NOT NULL,
    "format" smallint NOT NULL,
    "pipeline" varchar(100) NOT NULL,
    "generation" integer NOT NULL,
    "payload" bytea NOT NULL,
    "sha256" varchar(64) NOT NULL,
    "size" integer NOT NULL,
    "coverage" double precision NOT NULL,
    "models" jsonb,
    "cost_micros" bigint,
    "job_id" uuid,
    "built_at" timestamp with time zone NOT NULL,
    "copy_of" varchar(128),
    "origin" jsonb,
    "replaced_by" varchar(64) NOT NULL,
    "fix_ids" jsonb DEFAULT '[]'::jsonb NOT NULL,
    "expires_at" timestamp with time zone NOT NULL,
    "replaced_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_guide_previous_coverage_chk" CHECK ("story_guide_previous"."coverage" >= 0 and "story_guide_previous"."coverage" <= 1)
);

CREATE TABLE "story_guide_prints" (
    "text_key" varchar(64) PRIMARY KEY NOT NULL,
    "version" smallint NOT NULL,
    "artifact_sha256" varchar(64) NOT NULL,
    "language" varchar(16),
    "words" integer NOT NULL,
    "letters" integer NOT NULL,
    "sketch" bigint[] NOT NULL,
    "landmarks" bytea NOT NULL,
    "spots" bytea NOT NULL,
    "sections" jsonb NOT NULL,
    "hints" jsonb NOT NULL,
    "candidates_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_guide_prints_letters_chk" CHECK ("story_guide_prints"."letters" > 0 and "story_guide_prints"."words" >= 0)
);

CREATE TABLE "story_guide_fixes" (
    "text_key" varchar(64) NOT NULL,
    "id" uuid NOT NULL,
    "kind" varchar(32) NOT NULL,
    "target" jsonb NOT NULL,
    "data" jsonb NOT NULL,
    "from_section" integer,
    "from_offset" integer,
    "client_updated_at" timestamp with time zone NOT NULL,
    "made_at" timestamp with time zone NOT NULL,
    "deleted" boolean DEFAULT false NOT NULL,
    "revision" bigserial NOT NULL,
    "updated_by" integer,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT "story_guide_fixes_text_key_id_pk" PRIMARY KEY ("text_key", "id"),
    CONSTRAINT "story_guide_fixes_kind_not_empty_chk" CHECK (char_length("story_guide_fixes"."kind") >= 1),
    CONSTRAINT "story_guide_fixes_target_object_chk" CHECK (jsonb_typeof("story_guide_fixes"."target") = 'object'),
    CONSTRAINT "story_guide_fixes_data_object_chk" CHECK (jsonb_typeof("story_guide_fixes"."data") = 'object'),
    CONSTRAINT "story_guide_fixes_from_chk" CHECK (("story_guide_fixes"."from_section" is null and "story_guide_fixes"."from_offset" is null) or ("story_guide_fixes"."from_section" >= 0 and "story_guide_fixes"."from_offset" >= 0))
);

-- Foreign keys, after all tables exist (including cyclic relationships).
ALTER TABLE "api_key_libraries" ADD CONSTRAINT "api_key_libraries_api_key_id_api_keys_id_fk" FOREIGN KEY ("api_key_id") REFERENCES "public"."api_keys" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "api_key_libraries" ADD CONSTRAINT "api_key_libraries_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "api_keys" ADD CONSTRAINT "api_keys_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "api_keys" ADD CONSTRAINT "api_keys_created_by_users_id_fk" FOREIGN KEY ("created_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "bulk_runs" ADD CONSTRAINT "bulk_runs_requested_by_users_id_fk" FOREIGN KEY ("requested_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "bulk_runs" ADD CONSTRAINT "bulk_runs_api_key_id_api_keys_id_fk" FOREIGN KEY ("api_key_id") REFERENCES "public"."api_keys" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "audit_log" ADD CONSTRAINT "audit_log_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "audit_log" ADD CONSTRAINT "audit_log_api_key_id_api_keys_id_fk" FOREIGN KEY ("api_key_id") REFERENCES "public"."api_keys" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "auth_sessions" ADD CONSTRAINT "auth_sessions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "magic_access_tokens" ADD CONSTRAINT "magic_access_tokens_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "magic_access_tokens" ADD CONSTRAINT "magic_access_tokens_created_by_users_id_fk" FOREIGN KEY ("created_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "password_reset_tokens" ADD CONSTRAINT "password_reset_tokens_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "refresh_tokens" ADD CONSTRAINT "refresh_tokens_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "refresh_tokens" ADD CONSTRAINT "refresh_tokens_session_id_auth_sessions_id_fk" FOREIGN KEY ("session_id") REFERENCES "public"."auth_sessions" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_content_filter_genres" ADD CONSTRAINT "user_content_filter_genres_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_content_filter_genres" ADD CONSTRAINT "user_content_filter_genres_genre_id_genres_id_fk" FOREIGN KEY ("genre_id") REFERENCES "public"."genres" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_content_filter_tags" ADD CONSTRAINT "user_content_filter_tags_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_content_filter_tags" ADD CONSTRAINT "user_content_filter_tags_tag_id_tags_id_fk" FOREIGN KEY ("tag_id") REFERENCES "public"."tags" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_library_access" ADD CONSTRAINT "user_library_access_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_library_access" ADD CONSTRAINT "user_library_access_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_permissions" ADD CONSTRAINT "user_permissions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "comic_metadata" ADD CONSTRAINT "comic_metadata_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_custom_metadata_values" ADD CONSTRAINT "book_custom_metadata_values_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_custom_metadata_values" ADD CONSTRAINT "book_custom_metadata_values_field_id_custom_metadata_fields_id_fk" FOREIGN KEY ("field_id") REFERENCES "public"."custom_metadata_fields" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "custom_metadata_library_fields" ADD CONSTRAINT "custom_metadata_library_fields_field_id_custom_metadata_fields_id_fk" FOREIGN KEY ("field_id") REFERENCES "public"."custom_metadata_fields" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "custom_metadata_library_fields" ADD CONSTRAINT "custom_metadata_library_fields_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_plan_artifacts" ADD CONSTRAINT "migration_plan_artifacts_source_id_migration_sources_id_fk" FOREIGN KEY ("source_id") REFERENCES "public"."migration_sources" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_plan_artifacts" ADD CONSTRAINT "migration_plan_artifacts_profile_id_migration_profiles_id_fk" FOREIGN KEY ("profile_id") REFERENCES "public"."migration_profiles" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_plan_artifacts" ADD CONSTRAINT "migration_plan_artifacts_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "migration_plan_artifacts" ADD CONSTRAINT "migration_plan_artifacts_profile_source_fk" FOREIGN KEY ("profile_id", "source_id") REFERENCES "public"."migration_profiles" ("id", "source_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "migration_profiles" ADD CONSTRAINT "migration_profiles_source_id_migration_sources_id_fk" FOREIGN KEY ("source_id") REFERENCES "public"."migration_sources" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_profiles" ADD CONSTRAINT "migration_profiles_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "migration_run_metrics" ADD CONSTRAINT "migration_run_metrics_run_id_migration_runs_id_fk" FOREIGN KEY ("run_id") REFERENCES "public"."migration_runs" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_source_id_migration_sources_id_fk" FOREIGN KEY ("source_id") REFERENCES "public"."migration_sources" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_profile_id_migration_profiles_id_fk" FOREIGN KEY ("profile_id") REFERENCES "public"."migration_profiles" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_plan_artifact_id_migration_plan_artifacts_id_fk" FOREIGN KEY ("plan_artifact_id") REFERENCES "public"."migration_plan_artifacts" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_triggered_by_user_id_users_id_fk" FOREIGN KEY ("triggered_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_profile_source_fk" FOREIGN KEY ("profile_id", "source_id") REFERENCES "public"."migration_profiles" ("id", "source_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "migration_runs" ADD CONSTRAINT "migration_runs_plan_artifact_source_profile_fk" FOREIGN KEY ("plan_artifact_id", "source_id", "profile_id") REFERENCES "public"."migration_plan_artifacts" ("id", "source_id", "profile_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "migration_sources" ADD CONSTRAINT "migration_sources_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "library_folders" ADD CONSTRAINT "library_folders_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "library_docks" ADD CONSTRAINT "library_docks_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "library_docks" ADD CONSTRAINT "library_docks_target_folder_id_library_folders_id_fk" FOREIGN KEY ("target_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_files" ADD CONSTRAINT "book_files_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_files" ADD CONSTRAINT "book_files_library_folder_id_library_folders_id_fk" FOREIGN KEY ("library_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_files" ADD CONSTRAINT "book_files_book_folder_consistency_fk" FOREIGN KEY ("book_id", "library_folder_id") REFERENCES "public"."books" ("id", "library_folder_id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "books" ADD CONSTRAINT "books_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "books" ADD CONSTRAINT "books_library_folder_id_library_folders_id_fk" FOREIGN KEY ("library_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "books" ADD CONSTRAINT "books_primary_file_id_book_files_id_fk" FOREIGN KEY ("primary_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "books" ADD CONSTRAINT "books_library_folder_library_fk" FOREIGN KEY ("library_folder_id", "library_id") REFERENCES "public"."library_folders" ("id", "library_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "book_covers" ADD CONSTRAINT "book_covers_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_dismissals" ADD CONSTRAINT "book_duplicate_dismissals_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_dismissals" ADD CONSTRAINT "book_duplicate_dismissals_book_id_a_books_id_fk" FOREIGN KEY ("book_id_a") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_dismissals" ADD CONSTRAINT "book_duplicate_dismissals_book_id_b_books_id_fk" FOREIGN KEY ("book_id_b") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_group_members" ADD CONSTRAINT "book_duplicate_group_members_group_id_book_duplicate_groups_id_fk" FOREIGN KEY ("group_id") REFERENCES "public"."book_duplicate_groups" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_group_members" ADD CONSTRAINT "book_duplicate_group_members_scan_id_book_duplicate_scans_id_fk" FOREIGN KEY ("scan_id") REFERENCES "public"."book_duplicate_scans" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_group_members" ADD CONSTRAINT "book_duplicate_group_members_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_groups" ADD CONSTRAINT "book_duplicate_groups_scan_id_book_duplicate_scans_id_fk" FOREIGN KEY ("scan_id") REFERENCES "public"."book_duplicate_scans" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_groups" ADD CONSTRAINT "book_duplicate_groups_root_book_id_books_id_fk" FOREIGN KEY ("root_book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_pairs" ADD CONSTRAINT "book_duplicate_pairs_scan_id_book_duplicate_scans_id_fk" FOREIGN KEY ("scan_id") REFERENCES "public"."book_duplicate_scans" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_pairs" ADD CONSTRAINT "book_duplicate_pairs_group_id_book_duplicate_groups_id_fk" FOREIGN KEY ("group_id") REFERENCES "public"."book_duplicate_groups" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_pairs" ADD CONSTRAINT "book_duplicate_pairs_book_id_a_books_id_fk" FOREIGN KEY ("book_id_a") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_pairs" ADD CONSTRAINT "book_duplicate_pairs_book_id_b_books_id_fk" FOREIGN KEY ("book_id_b") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_resolutions" ADD CONSTRAINT "book_duplicate_resolutions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_resolutions" ADD CONSTRAINT "book_duplicate_resolutions_scan_id_book_duplicate_scans_id_fk" FOREIGN KEY ("scan_id") REFERENCES "public"."book_duplicate_scans" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_scan_keys" ADD CONSTRAINT "book_duplicate_scan_keys_scan_id_book_duplicate_scans_id_fk" FOREIGN KEY ("scan_id") REFERENCES "public"."book_duplicate_scans" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_scan_keys" ADD CONSTRAINT "book_duplicate_scan_keys_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_duplicate_scans" ADD CONSTRAINT "book_duplicate_scans_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_link_groups" ADD CONSTRAINT "book_link_groups_lead_book_id_books_id_fk" FOREIGN KEY ("lead_book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_link_groups" ADD CONSTRAINT "book_link_groups_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_links" ADD CONSTRAINT "book_links_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_links" ADD CONSTRAINT "book_links_group_id_book_link_groups_id_fk" FOREIGN KEY ("group_id") REFERENCES "public"."book_link_groups" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_links" ADD CONSTRAINT "book_links_linked_by_user_id_users_id_fk" FOREIGN KEY ("linked_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_merge_jobs" ADD CONSTRAINT "book_merge_jobs_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_merge_jobs" ADD CONSTRAINT "book_merge_jobs_requested_by_user_id_users_id_fk" FOREIGN KEY ("requested_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_merges" ADD CONSTRAINT "book_merges_target_book_id_books_id_fk" FOREIGN KEY ("target_book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_merges" ADD CONSTRAINT "book_merges_merged_by_user_id_users_id_fk" FOREIGN KEY ("merged_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_merges" ADD CONSTRAINT "book_merges_job_id_book_merge_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."book_merge_jobs" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_move_jobs" ADD CONSTRAINT "book_move_jobs_started_by_users_id_fk" FOREIGN KEY ("started_by") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_move_jobs" ADD CONSTRAINT "book_move_jobs_target_library_id_libraries_id_fk" FOREIGN KEY ("target_library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_move_jobs" ADD CONSTRAINT "book_move_jobs_target_folder_id_library_folders_id_fk" FOREIGN KEY ("target_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "collection_books" ADD CONSTRAINT "collection_books_collection_id_collections_id_fk" FOREIGN KEY ("collection_id") REFERENCES "public"."collections" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "collection_books" ADD CONSTRAINT "collection_books_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "collections" ADD CONSTRAINT "collections_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "smart_scope_kobo_subscriptions" ADD CONSTRAINT "smart_scope_kobo_subscriptions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "smart_scope_kobo_subscriptions" ADD CONSTRAINT "smart_scope_kobo_subscriptions_smart_scope_id_smart_scopes_id_fk" FOREIGN KEY ("smart_scope_id") REFERENCES "public"."smart_scopes" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "smart_scopes" ADD CONSTRAINT "smart_scopes_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_series_memberships" ADD CONSTRAINT "book_series_memberships_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_series_memberships" ADD CONSTRAINT "book_series_memberships_series_id_book_series_id_fk" FOREIGN KEY ("series_id") REFERENCES "public"."book_series" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "author_enrichment_queue" ADD CONSTRAINT "author_enrichment_queue_author_id_authors_id_fk" FOREIGN KEY ("author_id") REFERENCES "public"."authors" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_authors" ADD CONSTRAINT "book_authors_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_authors" ADD CONSTRAINT "book_authors_author_id_authors_id_fk" FOREIGN KEY ("author_id") REFERENCES "public"."authors" ("id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "book_chapter_jobs" ADD CONSTRAINT "book_chapter_jobs_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_chapter_jobs" ADD CONSTRAINT "book_chapter_jobs_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_chapter_versions" ADD CONSTRAINT "book_chapter_versions_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_chapter_versions" ADD CONSTRAINT "book_chapter_versions_created_by_users_id_fk" FOREIGN KEY ("created_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_community_ratings" ADD CONSTRAINT "book_community_ratings_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_genres" ADD CONSTRAINT "book_genres_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_genres" ADD CONSTRAINT "book_genres_genre_id_genres_id_fk" FOREIGN KEY ("genre_id") REFERENCES "public"."genres" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_metadata" ADD CONSTRAINT "book_metadata_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_metadata" ADD CONSTRAINT "book_metadata_series_id_book_series_id_fk" FOREIGN KEY ("series_id") REFERENCES "public"."book_series" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_metadata" ADD CONSTRAINT "book_metadata_chapters_updated_by_users_id_fk" FOREIGN KEY ("chapters_updated_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_metadata_fetch_queue" ADD CONSTRAINT "book_metadata_fetch_queue_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_provider_ids" ADD CONSTRAINT "book_provider_ids_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_tags" ADD CONSTRAINT "book_tags_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_tags" ADD CONSTRAINT "book_tags_tag_id_tags_id_fk" FOREIGN KEY ("tag_id") REFERENCES "public"."tags" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "chapter_lookup_queue" ADD CONSTRAINT "chapter_lookup_queue_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "chapter_lookup_queue" ADD CONSTRAINT "chapter_lookup_queue_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_narrators" ADD CONSTRAINT "book_narrators_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_narrators" ADD CONSTRAINT "book_narrators_narrator_id_narrators_id_fk" FOREIGN KEY ("narrator_id") REFERENCES "public"."narrators" ("id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "library_dir_scan_state" ADD CONSTRAINT "library_dir_scan_state_library_folder_id_library_folders_id_fk" FOREIGN KEY ("library_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "scan_jobs" ADD CONSTRAINT "scan_jobs_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotation_positions" ADD CONSTRAINT "annotation_positions_annotation_id_annotations_id_fk" FOREIGN KEY ("annotation_id") REFERENCES "public"."annotations" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotation_positions" ADD CONSTRAINT "annotation_positions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotation_positions" ADD CONSTRAINT "annotation_positions_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "annotation_sync_state" ADD CONSTRAINT "annotation_sync_state_annotation_id_annotations_id_fk" FOREIGN KEY ("annotation_id") REFERENCES "public"."annotations" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotation_sync_state" ADD CONSTRAINT "annotation_sync_state_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotations" ADD CONSTRAINT "annotations_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "annotations" ADD CONSTRAINT "annotations_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "audiobook_manifest_revisions" ADD CONSTRAINT "audiobook_manifest_revisions_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "audiobook_progress" ADD CONSTRAINT "audiobook_progress_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "audiobook_progress" ADD CONSTRAINT "audiobook_progress_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "audiobook_progress" ADD CONSTRAINT "audiobook_progress_current_file_id_book_files_id_fk" FOREIGN KEY ("current_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_journal_entries" ADD CONSTRAINT "book_journal_entries_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_journal_entries" ADD CONSTRAINT "book_journal_entries_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "bookmarks" ADD CONSTRAINT "bookmarks_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "bookmarks" ADD CONSTRAINT "bookmarks_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "bookmarks" ADD CONSTRAINT "bookmarks_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "reader_default_preferences" ADD CONSTRAINT "reader_default_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reader_preferences" ADD CONSTRAINT "reader_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reader_preferences" ADD CONSTRAINT "reader_preferences_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_attempts" ADD CONSTRAINT "reading_attempts_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_attempts" ADD CONSTRAINT "reading_attempts_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "reading_progress" ADD CONSTRAINT "reading_progress_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_progress" ADD CONSTRAINT "reading_progress_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_session_sync_cursors" ADD CONSTRAINT "reading_session_sync_cursors_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_session_sync_cursors" ADD CONSTRAINT "reading_session_sync_cursors_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_sessions" ADD CONSTRAINT "reading_sessions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_sessions" ADD CONSTRAINT "reading_sessions_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_sessions" ADD CONSTRAINT "reading_sessions_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "reading_sessions" ADD CONSTRAINT "reading_sessions_attempt_id_reading_attempts_id_fk" FOREIGN KEY ("attempt_id") REFERENCES "public"."reading_attempts" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "user_book_notes" ADD CONSTRAINT "user_book_notes_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_notes" ADD CONSTRAINT "user_book_notes_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_ratings" ADD CONSTRAINT "user_book_ratings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_ratings" ADD CONSTRAINT "user_book_ratings_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_read_aloud_sync_settings" ADD CONSTRAINT "user_book_read_aloud_sync_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_read_aloud_sync_settings" ADD CONSTRAINT "user_book_read_aloud_sync_settings_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_status" ADD CONSTRAINT "user_book_status_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_book_status" ADD CONSTRAINT "user_book_status_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_reading_daily_stats" ADD CONSTRAINT "user_reading_daily_stats_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_reading_daily_stats" ADD CONSTRAINT "user_reading_daily_stats_library_id_libraries_id_fk" FOREIGN KEY ("library_id") REFERENCES "public"."libraries" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_group_mappings" ADD CONSTRAINT "oidc_group_mappings_provider_id_oidc_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."oidc_providers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_identities" ADD CONSTRAINT "oidc_identities_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_identities" ADD CONSTRAINT "oidc_identities_provider_id_oidc_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."oidc_providers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_permission_grants" ADD CONSTRAINT "oidc_permission_grants_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_permission_grants" ADD CONSTRAINT "oidc_permission_grants_provider_id_oidc_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."oidc_providers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_sessions" ADD CONSTRAINT "oidc_sessions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_sessions" ADD CONSTRAINT "oidc_sessions_session_id_auth_sessions_id_fk" FOREIGN KEY ("session_id") REFERENCES "public"."auth_sessions" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "oidc_sessions" ADD CONSTRAINT "oidc_sessions_provider_id_oidc_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."oidc_providers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "oidc_states" ADD CONSTRAINT "oidc_states_provider_id_oidc_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."oidc_providers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "opds_users" ADD CONSTRAINT "opds_users_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_annotation_serves" ADD CONSTRAINT "kobo_annotation_serves_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_annotation_serves" ADD CONSTRAINT "kobo_annotation_serves_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_annotation_serves" ADD CONSTRAINT "kobo_annotation_serves_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_book_entitlements" ADD CONSTRAINT "kobo_book_entitlements_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_book_entitlements" ADD CONSTRAINT "kobo_book_entitlements_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_bookmark_links" ADD CONSTRAINT "kobo_bookmark_links_bookmark_id_bookmarks_id_fk" FOREIGN KEY ("bookmark_id") REFERENCES "public"."bookmarks" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_bookmark_links" ADD CONSTRAINT "kobo_bookmark_links_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_bookmark_links" ADD CONSTRAINT "kobo_bookmark_links_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_bookmark_links" ADD CONSTRAINT "kobo_bookmark_links_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_deliveries" ADD CONSTRAINT "kobo_device_deliveries_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_deliveries" ADD CONSTRAINT "kobo_device_deliveries_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_deliveries" ADD CONSTRAINT "kobo_device_deliveries_source_file_id_book_files_id_fk" FOREIGN KEY ("source_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_deliveries" ADD CONSTRAINT "kobo_device_deliveries_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_entitlement_tombstones" ADD CONSTRAINT "kobo_device_entitlement_tombstones_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_entitlement_tombstones" ADD CONSTRAINT "kobo_device_entitlement_tombstones_tombstone_fk" FOREIGN KEY ("user_id", "entitlement_id") REFERENCES "public"."kobo_entitlement_tombstones" ("user_id", "entitlement_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_reading_states" ADD CONSTRAINT "kobo_device_reading_states_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_reading_states" ADD CONSTRAINT "kobo_device_reading_states_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_reading_states" ADD CONSTRAINT "kobo_device_reading_states_delivery_id_kobo_device_deliveries_id_fk" FOREIGN KEY ("delivery_id") REFERENCES "public"."kobo_device_deliveries" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_reading_states" ADD CONSTRAINT "kobo_device_reading_states_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_devices" ADD CONSTRAINT "kobo_devices_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_entitlement_tombstones" ADD CONSTRAINT "kobo_entitlement_tombstones_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_known_positions" ADD CONSTRAINT "kobo_known_positions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_known_positions" ADD CONSTRAINT "kobo_known_positions_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_known_positions" ADD CONSTRAINT "kobo_known_positions_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_library_snapshots" ADD CONSTRAINT "kobo_library_snapshots_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_snapshot_books" ADD CONSTRAINT "kobo_snapshot_books_snapshot_id_kobo_library_snapshots_id_fk" FOREIGN KEY ("snapshot_id") REFERENCES "public"."kobo_library_snapshots" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_snapshot_books" ADD CONSTRAINT "kobo_snapshot_books_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_library_snapshots" ADD CONSTRAINT "kobo_device_library_snapshots_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_library_snapshots" ADD CONSTRAINT "kobo_device_library_snapshots_device_owner_fk" FOREIGN KEY ("device_id", "user_id") REFERENCES "public"."kobo_devices" ("id", "user_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_reading_states" ADD CONSTRAINT "kobo_reading_states_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_reading_states" ADD CONSTRAINT "kobo_reading_states_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_snapshot_books" ADD CONSTRAINT "kobo_device_snapshot_books_snapshot_id_kobo_device_library_snapshots_id_fk" FOREIGN KEY ("snapshot_id") REFERENCES "public"."kobo_device_library_snapshots" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_device_snapshot_books" ADD CONSTRAINT "kobo_device_snapshot_books_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_sync_history" ADD CONSTRAINT "kobo_sync_history_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "kobo_sync_history" ADD CONSTRAINT "kobo_sync_history_device_id_kobo_devices_id_fk" FOREIGN KEY ("device_id") REFERENCES "public"."kobo_devices" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "kobo_sync_settings" ADD CONSTRAINT "kobo_sync_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_dock_files" ADD CONSTRAINT "book_dock_files_target_library_id_libraries_id_fk" FOREIGN KEY ("target_library_id") REFERENCES "public"."libraries" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_files" ADD CONSTRAINT "book_dock_files_target_folder_id_library_folders_id_fk" FOREIGN KEY ("target_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_files" ADD CONSTRAINT "book_dock_files_uploaded_by_users_id_fk" FOREIGN KEY ("uploaded_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_files" ADD CONSTRAINT "book_dock_files_dock_id_library_docks_id_fk" FOREIGN KEY ("dock_id") REFERENCES "public"."library_docks" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_kept_files" ADD CONSTRAINT "book_dock_kept_files_dock_id_library_docks_id_fk" FOREIGN KEY ("dock_id") REFERENCES "public"."library_docks" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_kept_files" ADD CONSTRAINT "book_dock_kept_files_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_dock_unit_files" ADD CONSTRAINT "book_dock_unit_files_dock_file_id_book_dock_files_id_fk" FOREIGN KEY ("dock_file_id") REFERENCES "public"."book_dock_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_dedupe_aliases" ADD CONSTRAINT "book_request_dedupe_aliases_request_id_book_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."book_requests" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_dismissals" ADD CONSTRAINT "book_request_dismissals_request_id_book_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."book_requests" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_dismissals" ADD CONSTRAINT "book_request_dismissals_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_subscribers" ADD CONSTRAINT "book_request_subscribers_request_id_book_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."book_requests" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_subscribers" ADD CONSTRAINT "book_request_subscribers_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_target_library_id_libraries_id_fk" FOREIGN KEY ("target_library_id") REFERENCES "public"."libraries" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_target_folder_id_library_folders_id_fk" FOREIGN KEY ("target_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_created_by_user_id_users_id_fk" FOREIGN KEY ("created_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_decided_by_user_id_users_id_fk" FOREIGN KEY ("decided_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_matched_book_id_books_id_fk" FOREIGN KEY ("matched_book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_book_dock_file_id_book_dock_files_id_fk" FOREIGN KEY ("book_dock_file_id") REFERENCES "public"."book_dock_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_fulfiller_user_id_users_id_fk" FOREIGN KEY ("fulfiller_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_companion_request_id_book_requests_id_fk" FOREIGN KEY ("companion_request_id") REFERENCES "public"."book_requests" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_requests" ADD CONSTRAINT "book_requests_target_book_id_books_id_fk" FOREIGN KEY ("target_book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_request_downloads" ADD CONSTRAINT "book_request_downloads_request_id_book_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."book_requests" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_request_downloads" ADD CONSTRAINT "book_request_downloads_download_client_id_download_clients_id_fk" FOREIGN KEY ("download_client_id") REFERENCES "public"."download_clients" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_request_downloads" ADD CONSTRAINT "book_request_downloads_indexer_id_request_indexers_id_fk" FOREIGN KEY ("indexer_id") REFERENCES "public"."request_indexers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_request_downloads" ADD CONSTRAINT "book_request_downloads_uploaded_by_user_id_users_id_fk" FOREIGN KEY ("uploaded_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_request_downloads" ADD CONSTRAINT "book_request_downloads_book_dock_file_id_book_dock_files_id_fk" FOREIGN KEY ("book_dock_file_id") REFERENCES "public"."book_dock_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_request_upload_files" ADD CONSTRAINT "book_request_upload_files_download_id_book_request_downloads_id_fk" FOREIGN KEY ("download_id") REFERENCES "public"."book_request_downloads" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "download_client_path_mappings" ADD CONSTRAINT "download_client_path_mappings_download_client_id_download_clients_id_fk" FOREIGN KEY ("download_client_id") REFERENCES "public"."download_clients" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "request_indexers" ADD CONSTRAINT "request_indexers_manager_id_request_indexer_managers_id_fk" FOREIGN KEY ("manager_id") REFERENCES "public"."request_indexer_managers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "file_write_log" ADD CONSTRAINT "file_write_log_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "file_write_log" ADD CONSTRAINT "file_write_log_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "file_write_log" ADD CONSTRAINT "file_write_log_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_templates" ADD CONSTRAINT "email_templates_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_providers" ADD CONSTRAINT "email_providers_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_group_members" ADD CONSTRAINT "email_recipient_group_members_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_group_members" ADD CONSTRAINT "email_recipient_group_members_group_id_email_recipient_groups_id_fk" FOREIGN KEY ("group_id") REFERENCES "public"."email_recipient_groups" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_group_members" ADD CONSTRAINT "email_recipient_group_members_recipient_id_email_recipients_id_fk" FOREIGN KEY ("recipient_id") REFERENCES "public"."email_recipients" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_group_members" ADD CONSTRAINT "email_recipient_group_members_group_user_fk" FOREIGN KEY ("group_id", "user_id") REFERENCES "public"."email_recipient_groups" ("id", "user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_group_members" ADD CONSTRAINT "email_recipient_group_members_recipient_user_fk" FOREIGN KEY ("recipient_id", "user_id") REFERENCES "public"."email_recipients" ("id", "user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_groups" ADD CONSTRAINT "email_recipient_groups_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipient_groups" ADD CONSTRAINT "email_recipient_groups_default_template_id_email_templates_id_fk" FOREIGN KEY ("default_template_id") REFERENCES "public"."email_templates" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_recipients" ADD CONSTRAINT "email_recipients_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_recipients" ADD CONSTRAINT "email_recipients_default_template_id_email_templates_id_fk" FOREIGN KEY ("default_template_id") REFERENCES "public"."email_templates" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_preferences" ADD CONSTRAINT "email_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_preferences" ADD CONSTRAINT "email_preferences_default_provider_id_email_providers_id_fk" FOREIGN KEY ("default_provider_id") REFERENCES "public"."email_providers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_preferences" ADD CONSTRAINT "email_preferences_default_recipient_id_email_recipients_id_fk" FOREIGN KEY ("default_recipient_id") REFERENCES "public"."email_recipients" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_preferences" ADD CONSTRAINT "email_preferences_default_template_id_email_templates_id_fk" FOREIGN KEY ("default_template_id") REFERENCES "public"."email_templates" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_preferences" ADD CONSTRAINT "email_preferences_default_recipient_owner_fk" FOREIGN KEY ("default_recipient_id", "user_id") REFERENCES "public"."email_recipients" ("id", "user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
ALTER TABLE "email_send_log" ADD CONSTRAINT "email_send_log_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "email_send_log" ADD CONSTRAINT "email_send_log_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_send_log" ADD CONSTRAINT "email_send_log_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_send_log" ADD CONSTRAINT "email_send_log_provider_id_email_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."email_providers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "email_send_log" ADD CONSTRAINT "email_send_log_template_id_email_templates_id_fk" FOREIGN KEY ("template_id") REFERENCES "public"."email_templates" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "dismissed_duplicate_pairs" ADD CONSTRAINT "dismissed_duplicate_pairs_dismissed_by_users_id_fk" FOREIGN KEY ("dismissed_by") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "dismissed_inline_duplicate_pairs" ADD CONSTRAINT "dismissed_inline_duplicate_pairs_dismissed_by_users_id_fk" FOREIGN KEY ("dismissed_by") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "server_fonts" ADD CONSTRAINT "server_fonts_uploaded_by_users_id_fk" FOREIGN KEY ("uploaded_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "user_fonts" ADD CONSTRAINT "user_fonts_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_file_chapters" ADD CONSTRAINT "book_file_chapters_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_file_hash_history" ADD CONSTRAINT "book_file_hash_history_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_book_hash_links" ADD CONSTRAINT "koreader_book_hash_links_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_book_hash_links" ADD CONSTRAINT "koreader_book_hash_links_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_bookmark_links" ADD CONSTRAINT "koreader_bookmark_links_bookmark_id_bookmarks_id_fk" FOREIGN KEY ("bookmark_id") REFERENCES "public"."bookmarks" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_bookmark_links" ADD CONSTRAINT "koreader_bookmark_links_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_delivery_settings" ADD CONSTRAINT "koreader_device_delivery_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_delivery_settings" ADD CONSTRAINT "koreader_device_delivery_settings_credential_id_koreader_users_id_fk" FOREIGN KEY ("credential_id") REFERENCES "public"."koreader_users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_names" ADD CONSTRAINT "koreader_device_names_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_progress" ADD CONSTRAINT "koreader_device_progress_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_progress" ADD CONSTRAINT "koreader_device_progress_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_retirements" ADD CONSTRAINT "koreader_device_retirements_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_settings" ADD CONSTRAINT "koreader_device_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_device_sweeps" ADD CONSTRAINT "koreader_device_sweeps_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_page_stats" ADD CONSTRAINT "koreader_page_stats_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_page_stats" ADD CONSTRAINT "koreader_page_stats_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_progress_reset_devices" ADD CONSTRAINT "koreader_progress_reset_devices_reset_fk" FOREIGN KEY ("user_id", "book_file_id") REFERENCES "public"."koreader_progress_resets" ("user_id", "book_file_id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_progress_resets" ADD CONSTRAINT "koreader_progress_resets_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_progress_resets" ADD CONSTRAINT "koreader_progress_resets_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_session_tombstones" ADD CONSTRAINT "koreader_session_tombstones_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_session_tombstones" ADD CONSTRAINT "koreader_session_tombstones_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_unmatched_book_devices" ADD CONSTRAINT "koreader_unmatched_book_devices_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_unmatched_book_devices" ADD CONSTRAINT "koreader_unmatched_book_devices_user_hash_fk" FOREIGN KEY ("user_id", "hash") REFERENCES "public"."koreader_unmatched_books" ("user_id", "hash") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_unmatched_books" ADD CONSTRAINT "koreader_unmatched_books_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_user_settings" ADD CONSTRAINT "koreader_user_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "koreader_users" ADD CONSTRAINT "koreader_users_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_achievement_resets" ADD CONSTRAINT "user_achievement_resets_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_achievements" ADD CONSTRAINT "user_achievements_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_achievements" ADD CONSTRAINT "user_achievements_achievement_key_achievements_key_fk" FOREIGN KEY ("achievement_key") REFERENCES "public"."achievements" ("key") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "hardcover_book_state" ADD CONSTRAINT "hardcover_book_state_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "hardcover_book_state" ADD CONSTRAINT "hardcover_book_state_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "hardcover_user_settings" ADD CONSTRAINT "hardcover_user_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "readwise_user_settings" ADD CONSTRAINT "readwise_user_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "book_file_audio_timelines" ADD CONSTRAINT "book_file_audio_timelines_file_id_book_files_id_fk" FOREIGN KEY ("file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_job_events" ADD CONSTRAINT "read_aloud_job_events_job_id_read_aloud_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."read_aloud_jobs" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_job_reports" ADD CONSTRAINT "read_aloud_job_reports_job_id_read_aloud_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."read_aloud_jobs" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_jobs" ADD CONSTRAINT "read_aloud_jobs_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_jobs" ADD CONSTRAINT "read_aloud_jobs_requested_by_user_id_users_id_fk" FOREIGN KEY ("requested_by_user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_jobs" ADD CONSTRAINT "read_aloud_jobs_output_file_id_book_files_id_fk" FOREIGN KEY ("output_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "read_aloud_jobs" ADD CONSTRAINT "read_aloud_jobs_replace_file_id_book_files_id_fk" FOREIGN KEY ("replace_file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "storygraph_book_state" ADD CONSTRAINT "storygraph_book_state_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "storygraph_book_state" ADD CONSTRAINT "storygraph_book_state_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "storygraph_user_settings" ADD CONSTRAINT "storygraph_user_settings_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "shared_reading_insight_view_sessions" ADD CONSTRAINT "shared_reading_insight_view_sessions_viewer_user_id_users_id_fk" FOREIGN KEY ("viewer_user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "shared_reading_insight_view_sessions" ADD CONSTRAINT "shared_reading_insight_view_sessions_subject_user_id_users_id_fk" FOREIGN KEY ("subject_user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "user_preferences" ADD CONSTRAINT "user_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_book_preferences" ADD CONSTRAINT "tts_book_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_book_preferences" ADD CONSTRAINT "tts_book_preferences_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_book_preferences" ADD CONSTRAINT "tts_book_preferences_provider_id_tts_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."tts_providers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "tts_reading_position" ADD CONSTRAINT "tts_reading_position_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_reading_position" ADD CONSTRAINT "tts_reading_position_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_user_preferences" ADD CONSTRAINT "tts_user_preferences_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "tts_user_preferences" ADD CONSTRAINT "tts_user_preferences_provider_id_tts_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."tts_providers" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_target_library_id_libraries_id_fk" FOREIGN KEY ("target_library_id") REFERENCES "public"."libraries" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_target_folder_id_library_folders_id_fk" FOREIGN KEY ("target_folder_id") REFERENCES "public"."library_folders" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_target_book_id_books_id_fk" FOREIGN KEY ("target_book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_target_request_file_id_book_request_upload_files_id_fk" FOREIGN KEY ("target_request_file_id") REFERENCES "public"."book_request_upload_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "upload_sessions" ADD CONSTRAINT "upload_sessions_result_book_id_books_id_fk" FOREIGN KEY ("result_book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "metadata_http_provider_icons" ADD CONSTRAINT "metadata_http_provider_icons_provider_id_metadata_http_providers_id_fk" FOREIGN KEY ("provider_id") REFERENCES "public"."metadata_http_providers" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "metadata_http_providers" ADD CONSTRAINT "metadata_http_providers_created_by_users_id_fk" FOREIGN KEY ("created_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "delivery_artifacts" ADD CONSTRAINT "delivery_artifacts_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "delivery_artifacts" ADD CONSTRAINT "delivery_artifacts_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "delivery_inspections" ADD CONSTRAINT "delivery_inspections_book_file_id_book_files_id_fk" FOREIGN KEY ("book_file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "story_edits" ADD CONSTRAINT "story_edits_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "story_edits" ADD CONSTRAINT "story_edits_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "ai_quota_waits" ADD CONSTRAINT "ai_quota_waits_connection_id_ai_connections_id_fk" FOREIGN KEY ("connection_id") REFERENCES "public"."ai_connections" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "ai_usage" ADD CONSTRAINT "ai_usage_connection_id_ai_connections_id_fk" FOREIGN KEY ("connection_id") REFERENCES "public"."ai_connections" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "ai_usage" ADD CONSTRAINT "ai_usage_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "ai_artifacts" ADD CONSTRAINT "ai_artifacts_job_id_ai_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."ai_jobs" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "ai_job_events" ADD CONSTRAINT "ai_job_events_job_id_ai_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."ai_jobs" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "ai_job_steps" ADD CONSTRAINT "ai_job_steps_job_id_ai_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."ai_jobs" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "ai_jobs" ADD CONSTRAINT "ai_jobs_requested_by_users_id_fk" FOREIGN KEY ("requested_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "ai_step_timings" ADD CONSTRAINT "ai_step_timings_connection_id_ai_connections_id_fk" FOREIGN KEY ("connection_id") REFERENCES "public"."ai_connections" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "ai_step_timings" ADD CONSTRAINT "ai_step_timings_job_id_ai_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."ai_jobs" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "book_file_texts" ADD CONSTRAINT "book_file_texts_file_id_book_files_id_fk" FOREIGN KEY ("file_id") REFERENCES "public"."book_files" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "story_guide_import_batches" ADD CONSTRAINT "story_guide_import_batches_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "story_guide_imports" ADD CONSTRAINT "story_guide_imports_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users" ("id") ON DELETE CASCADE ON UPDATE NO ACTION;
ALTER TABLE "story_guide_imports" ADD CONSTRAINT "story_guide_imports_batch_id_story_guide_import_batches_id_fk" FOREIGN KEY ("batch_id") REFERENCES "public"."story_guide_import_batches" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "story_guide_imports" ADD CONSTRAINT "story_guide_imports_book_id_books_id_fk" FOREIGN KEY ("book_id") REFERENCES "public"."books" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "story_guide_imports" ADD CONSTRAINT "story_guide_imports_file_id_book_files_id_fk" FOREIGN KEY ("file_id") REFERENCES "public"."book_files" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "story_guide_matches" ADD CONSTRAINT "story_guide_matches_chosen_by_users_id_fk" FOREIGN KEY ("chosen_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "story_guide_previous" ADD CONSTRAINT "story_guide_previous_job_id_ai_jobs_id_fk" FOREIGN KEY ("job_id") REFERENCES "public"."ai_jobs" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;
ALTER TABLE "story_guide_fixes" ADD CONSTRAINT "story_guide_fixes_updated_by_users_id_fk" FOREIGN KEY ("updated_by") REFERENCES "public"."users" ("id") ON DELETE SET NULL ON UPDATE NO ACTION;

-- Explicit indexes, including expression, partial, trigram and vector indexes.
CREATE INDEX "api_key_libraries_library_idx" ON "api_key_libraries" USING btree ("library_id");
CREATE INDEX "api_keys_user_active_idx" ON "api_keys" USING btree ("user_id") WHERE "api_keys"."revoked_at" is null;
CREATE INDEX "api_keys_created_by_idx" ON "api_keys" USING btree ("created_by");
CREATE INDEX "bulk_runs_status_created_idx" ON "bulk_runs" USING btree ("status", "created_at");
CREATE INDEX "bulk_runs_requested_by_created_idx" ON "bulk_runs" USING btree ("requested_by", "created_at" desc);
CREATE INDEX "bulk_runs_finished_idx" ON "bulk_runs" USING btree ("finished_at" desc, "id" desc);
CREATE INDEX "bulk_runs_requested_by_finished_idx" ON "bulk_runs" USING btree ("requested_by", "finished_at" desc, "id" desc);
CREATE INDEX "idx_audit_user_id" ON "audit_log" USING btree ("user_id");
CREATE INDEX "idx_audit_actor_username" ON "audit_log" USING btree ("actor_username");
CREATE INDEX "idx_audit_actor_username_trgm" ON "audit_log" USING gin ("actor_username" gin_trgm_ops);
CREATE INDEX "idx_audit_resource" ON "audit_log" USING btree ("resource", "resource_id");
CREATE INDEX "idx_audit_resource_id" ON "audit_log" USING btree ("resource_id");
CREATE INDEX "idx_audit_resource_trgm" ON "audit_log" USING gin ("resource" gin_trgm_ops);
CREATE INDEX "idx_audit_action" ON "audit_log" USING btree ("action");
CREATE INDEX "idx_audit_action_trgm" ON "audit_log" USING gin ("action" gin_trgm_ops);
CREATE INDEX "idx_audit_description_trgm" ON "audit_log" USING gin ("description" gin_trgm_ops);
CREATE INDEX "idx_audit_resource_label_trgm" ON "audit_log" USING gin ("resource_label" gin_trgm_ops);
CREATE INDEX "idx_audit_meta_text_trgm" ON "audit_log" USING gin (("meta"::text) gin_trgm_ops);
CREATE INDEX "idx_audit_ip" ON "audit_log" USING btree ("ip");
CREATE INDEX "idx_audit_api_key_id" ON "audit_log" USING btree ("api_key_id");
CREATE INDEX "idx_audit_created_at" ON "audit_log" USING btree ("created_at");
CREATE INDEX "idx_audit_reading_insights_access" ON "audit_log" USING btree ("resource", "resource_id", "action", "created_at");
CREATE INDEX "auth_sessions_user_id_idx" ON "auth_sessions" USING btree ("user_id");
CREATE INDEX "auth_sessions_expires_at_idx" ON "auth_sessions" USING btree ("expires_at");
CREATE INDEX "magic_access_tokens_user_id_idx" ON "magic_access_tokens" USING btree ("user_id");
CREATE INDEX "password_reset_tokens_user_id_idx" ON "password_reset_tokens" USING btree ("user_id");
CREATE INDEX "password_reset_tokens_expires_at_idx" ON "password_reset_tokens" USING btree ("expires_at");
CREATE INDEX "refresh_tokens_user_id_idx" ON "refresh_tokens" USING btree ("user_id");
CREATE INDEX "refresh_tokens_session_id_idx" ON "refresh_tokens" USING btree ("session_id");
CREATE INDEX "refresh_tokens_expires_at_idx" ON "refresh_tokens" USING btree ("expires_at");
CREATE INDEX "user_content_filter_genres_genre_id_idx" ON "user_content_filter_genres" USING btree ("genre_id");
CREATE INDEX "user_content_filter_tags_tag_id_idx" ON "user_content_filter_tags" USING btree ("tag_id");
CREATE INDEX "user_library_access_library_user_idx" ON "user_library_access" USING btree ("library_id", "user_id");
CREATE UNIQUE INDEX "users_username_lower_uidx" ON "users" USING btree (lower("username"));
CREATE UNIQUE INDEX "users_email_lower_uidx" ON "users" USING btree (lower("email")) WHERE "users"."email" is not null;
CREATE UNIQUE INDEX "users_oidc_subject_issuer_uidx" ON "users" USING btree ("oidc_subject", "oidc_issuer") WHERE "users"."oidc_subject" is not null and "users"."oidc_issuer" is not null;
CREATE INDEX "users_last_authenticated_at_idx" ON "users" USING btree ("last_authenticated_at");
CREATE INDEX "book_custom_metadata_values_field_idx" ON "book_custom_metadata_values" USING btree ("field_id");
CREATE UNIQUE INDEX "custom_metadata_fields_key_uidx" ON "custom_metadata_fields" USING btree ("key");
CREATE INDEX "custom_metadata_fields_active_order_idx" ON "custom_metadata_fields" USING btree ("archived_at", "display_order", "label");
CREATE INDEX "custom_metadata_library_fields_field_idx" ON "custom_metadata_library_fields" USING btree ("field_id");
CREATE INDEX "custom_metadata_library_fields_library_order_idx" ON "custom_metadata_library_fields" USING btree ("library_id", "display_order", "field_id");
CREATE UNIQUE INDEX "custom_icons_slug_uidx" ON "custom_icons" USING btree ("slug");
CREATE UNIQUE INDEX "migration_plan_artifacts_plan_hash_uidx" ON "migration_plan_artifacts" USING btree ("plan_hash");
CREATE INDEX "migration_plan_artifacts_source_id_idx" ON "migration_plan_artifacts" USING btree ("source_id");
CREATE INDEX "migration_plan_artifacts_profile_id_idx" ON "migration_plan_artifacts" USING btree ("profile_id");
CREATE UNIQUE INDEX "migration_profiles_source_name_version_uidx" ON "migration_profiles" USING btree ("source_id", "name", "version");
CREATE INDEX "migration_profiles_source_id_idx" ON "migration_profiles" USING btree ("source_id");
CREATE UNIQUE INDEX "migration_run_metrics_run_stage_entity_uidx" ON "migration_run_metrics" USING btree ("run_id", "stage", "entity_type");
CREATE INDEX "migration_run_metrics_run_id_idx" ON "migration_run_metrics" USING btree ("run_id");
CREATE INDEX "migration_runs_source_target_state_idx" ON "migration_runs" USING btree ("source_id", "target_key", "state");
CREATE INDEX "migration_runs_state_idx" ON "migration_runs" USING btree ("state");
CREATE UNIQUE INDEX "migration_sources_type_name_uidx" ON "migration_sources" USING btree ("type", "name");
CREATE INDEX "migration_sources_created_by_user_id_idx" ON "migration_sources" USING btree ("created_by_user_id");
CREATE UNIQUE INDEX "libraries_name_lower_uidx" ON "libraries" USING btree (lower("name"));
CREATE INDEX "library_folders_library_id_idx" ON "library_folders" USING btree ("library_id");
CREATE UNIQUE INDEX "library_folders_library_path_uidx" ON "library_folders" USING btree ("library_id", "path");
CREATE UNIQUE INDEX "library_docks_folder_name_lower_uidx" ON "library_docks" USING btree (lower("folder_name"));
CREATE INDEX "library_docks_target_folder_id_idx" ON "library_docks" USING btree ("target_folder_id");
CREATE UNIQUE INDEX "book_files_public_id_uidx" ON "book_files" USING btree ("public_id");
CREATE UNIQUE INDEX "book_files_absolute_path_uidx" ON "book_files" USING btree ("absolute_path");
CREATE INDEX "book_files_book_id_idx" ON "book_files" USING btree ("book_id");
CREATE INDEX "book_files_change_timestamp_idx" ON "book_files" USING btree (greatest("created_at", "updated_at") desc);
CREATE INDEX "book_files_library_folder_id_idx" ON "book_files" USING btree ("library_folder_id");
CREATE INDEX "book_files_file_hash_idx" ON "book_files" USING btree ("file_hash");
CREATE INDEX "book_files_ino_idx" ON "book_files" USING btree ("ino");
CREATE INDEX "book_files_format_idx" ON "book_files" USING btree ("format");
CREATE INDEX "book_files_media_overlay_available_idx" ON "book_files" USING btree ("media_overlay_available") WHERE "book_files"."media_overlay_available" = true;
CREATE INDEX "book_files_library_folder_file_hash_idx" ON "book_files" USING btree ("library_folder_id", "file_hash");
CREATE INDEX "book_files_library_folder_ino_idx" ON "book_files" USING btree ("library_folder_id", "ino");
CREATE UNIQUE INDEX "books_library_id_folder_path_idx" ON "books" USING btree ("library_id", "folder_path");
CREATE INDEX "books_primary_file_id_idx" ON "books" USING btree ("primary_file_id");
CREATE INDEX "books_library_status_id_idx" ON "books" USING btree ("library_id", "status", "id");
CREATE INDEX "books_library_added_at_idx" ON "books" USING btree ("library_id", "added_at" desc);
CREATE INDEX "books_library_visible_added_id_idx" ON "books" USING btree ("library_id", "added_at" desc, "id") WHERE "books"."status" <> 'processing';
CREATE INDEX "books_library_author_sort_id_idx" ON "books" USING btree ("library_id", "primary_author_sort_name" asc nulls last, "id") WHERE "books"."status" <> 'processing';
CREATE INDEX "books_library_author_sort_desc_id_idx" ON "books" USING btree ("library_id", "primary_author_sort_name" desc nulls last, "id") WHERE "books"."status" <> 'processing';
CREATE INDEX "book_duplicate_dismissals_user_created_idx" ON "book_duplicate_dismissals" USING btree ("user_id", "created_at" desc);
CREATE INDEX "book_duplicate_group_members_scan_book_idx" ON "book_duplicate_group_members" USING btree ("scan_id", "book_id");
CREATE UNIQUE INDEX "book_duplicate_groups_scan_root_uidx" ON "book_duplicate_groups" USING btree ("scan_id", "root_book_id") WHERE "book_duplicate_groups"."kind" = 'duplicate';
CREATE INDEX "book_duplicate_groups_scan_id_idx" ON "book_duplicate_groups" USING btree ("scan_id", "id");
CREATE INDEX "book_duplicate_groups_scan_kind_idx" ON "book_duplicate_groups" USING btree ("scan_id", "kind", "id");
CREATE INDEX "book_duplicate_groups_scan_member_count_idx" ON "book_duplicate_groups" USING btree ("scan_id", "member_count");
CREATE INDEX "book_duplicate_groups_scan_reclaimable_idx" ON "book_duplicate_groups" USING btree ("scan_id", ("member_bytes_total" - "member_bytes_max") desc);
CREATE INDEX "book_duplicate_groups_scan_confidence_idx" ON "book_duplicate_groups" USING btree ("scan_id", "confidence");
CREATE INDEX "book_duplicate_pairs_group_idx" ON "book_duplicate_pairs" USING btree ("group_id");
CREATE INDEX "book_duplicate_pairs_scan_a_idx" ON "book_duplicate_pairs" USING btree ("scan_id", "book_id_a");
CREATE INDEX "book_duplicate_pairs_scan_b_idx" ON "book_duplicate_pairs" USING btree ("scan_id", "book_id_b");
CREATE INDEX "book_duplicate_resolutions_user_created_idx" ON "book_duplicate_resolutions" USING btree ("user_id", "created_at" desc);
CREATE INDEX "book_duplicate_resolutions_running_idx" ON "book_duplicate_resolutions" USING btree ("status") WHERE "book_duplicate_resolutions"."status" = 'running';
CREATE INDEX "book_duplicate_scan_keys_lookup_idx" ON "book_duplicate_scan_keys" USING btree ("scan_id", "kind", "value", "book_id");
CREATE INDEX "book_duplicate_scans_user_created_idx" ON "book_duplicate_scans" USING btree ("user_id", "created_at" desc);
CREATE INDEX "book_duplicate_scans_status_idx" ON "book_duplicate_scans" USING btree ("status");
CREATE INDEX "book_links_group_book_idx" ON "book_links" USING btree ("group_id", "book_id");
CREATE INDEX "book_merge_jobs_unfinished_idx" ON "book_merge_jobs" USING btree ("status") WHERE "book_merge_jobs"."status" not in ('done', 'failed', 'rolled_back');
CREATE INDEX "book_merge_jobs_library_idx" ON "book_merge_jobs" USING btree ("library_id");
CREATE INDEX "book_merge_jobs_finish_idx" ON "book_merge_jobs" USING btree (coalesce("finished_at", "updated_at") desc, "id" desc) WHERE "book_merge_jobs"."status" in ('done', 'failed', 'rolled_back');
CREATE INDEX "book_merge_jobs_user_finish_idx" ON "book_merge_jobs" USING btree ("requested_by_user_id", coalesce("finished_at", "updated_at") desc, "id" desc) WHERE "book_merge_jobs"."status" in ('done', 'failed', 'rolled_back');
CREATE INDEX "book_merges_target_book_id_idx" ON "book_merges" USING btree ("target_book_id");
CREATE INDEX "book_move_jobs_status_idx" ON "book_move_jobs" USING btree ("status");
CREATE INDEX "book_move_jobs_started_at_idx" ON "book_move_jobs" USING btree ("started_at" desc);
CREATE INDEX "collection_books_book_id_idx" ON "collection_books" USING btree ("book_id");
CREATE INDEX "collection_books_collection_position_idx" ON "collection_books" USING btree ("collection_id", "position");
CREATE UNIQUE INDEX "collections_user_name_uidx" ON "collections" USING btree ("user_id", "name");
CREATE INDEX "collections_user_display_name_idx" ON "collections" USING btree ("user_id", "display_order", "name");
CREATE INDEX "collections_public_display_name_idx" ON "collections" USING btree ("is_public", "display_order", "name");
CREATE INDEX "smart_scope_kobo_subscriptions_smart_scope_id_idx" ON "smart_scope_kobo_subscriptions" USING btree ("smart_scope_id");
CREATE UNIQUE INDEX "book_series_normalized_name_kind_uidx" ON "book_series" USING btree ("normalized_name", "kind");
CREATE INDEX "book_series_kind_idx" ON "book_series" USING btree ("kind") WHERE "book_series"."kind" <> 'books';
CREATE INDEX "book_series_name_trgm_idx" ON "book_series" USING gin ("name" gin_trgm_ops);
CREATE INDEX "book_series_name_unaccent_trgm_idx" ON "book_series" USING gin (public.bookorbit_unaccent("name") gin_trgm_ops);
CREATE INDEX "book_series_name_lower_idx" ON "book_series" USING btree (lower("name"));
CREATE UNIQUE INDEX "book_series_memberships_book_display_uidx" ON "book_series_memberships" USING btree ("book_id", "display_order");
CREATE INDEX "book_series_memberships_series_order_book_idx" ON "book_series_memberships" USING btree ("series_id", (CASE WHEN "series_unit" IN ('chapter', 'issue') THEN 1 WHEN "series_unit" IS NULL AND "series_index" IS NULL THEN 2 ELSE 0 END), "series_order_date", (ARRAY[split_part("series_volume_index", '.', 1)::numeric, CASE WHEN "series_volume_index" IS NULL THEN NULL WHEN strpos("series_volume_index", '.') = 0 THEN -1::numeric ELSE split_part("series_volume_index", '.', 2)::numeric END]), (CASE WHEN "series_index" IS NULL THEN NULL ELSE ARRAY[split_part("series_index", '.', 1)::numeric, CASE WHEN strpos("series_index", '.') = 0 THEN -1::numeric ELSE split_part("series_index", '.', 2)::numeric END] END), "series_index" COLLATE "C", "book_id");
CREATE INDEX "book_series_memberships_series_order_date_idx" ON "book_series_memberships" USING btree ("series_id", "series_order_date", "book_id") WHERE "book_series_memberships"."series_order_date" is not null;
CREATE INDEX "book_series_memberships_book_display_idx" ON "book_series_memberships" USING btree ("book_id", "display_order");
CREATE INDEX "author_enrichment_queue_status_next_attempt_idx" ON "author_enrichment_queue" USING btree ("status", "next_attempt_at");
CREATE INDEX "author_enrichment_queue_next_attempt_idx" ON "author_enrichment_queue" USING btree ("next_attempt_at");
CREATE UNIQUE INDEX "author_enrichment_queue_single_processing_idx" ON "author_enrichment_queue" USING btree ("status") WHERE "author_enrichment_queue"."status" = 'processing';
CREATE INDEX "authors_name_trgm_idx" ON "authors" USING gin ("name" gin_trgm_ops);
CREATE INDEX "authors_name_unaccent_trgm_idx" ON "authors" USING gin (public.bookorbit_unaccent("name") gin_trgm_ops);
CREATE INDEX "authors_name_normalized_key_idx" ON "authors" USING btree (lower(btrim(regexp_replace(replace("name", chr(160), ' '), '[[:space:]]+', ' ', 'g'))));
CREATE INDEX "book_authors_author_id_idx" ON "book_authors" USING btree ("author_id");
CREATE INDEX "book_authors_book_display_idx" ON "book_authors" USING btree ("book_id", "display_order");
CREATE INDEX "book_authors_book_display_author_idx" ON "book_authors" USING btree ("book_id", "display_order", "author_id");
CREATE INDEX "bcj_status_created_idx" ON "book_chapter_jobs" USING btree ("status", "created_at");
CREATE UNIQUE INDEX "bcj_request_idx" ON "book_chapter_jobs" USING btree ("user_id", "book_id", "kind", "base_revision");
CREATE INDEX "bcv_book_created_idx" ON "book_chapter_versions" USING btree ("book_id", "created_at");
CREATE INDEX "bcv_created_by_idx" ON "book_chapter_versions" USING btree ("created_by") WHERE "book_chapter_versions"."created_by" is not null;
CREATE INDEX "book_community_ratings_provider_idx" ON "book_community_ratings" USING btree ("provider");
CREATE INDEX "book_community_ratings_rating_book_idx" ON "book_community_ratings" USING btree ("rating", "book_id");
CREATE INDEX "book_community_ratings_provider_rating_book_idx" ON "book_community_ratings" USING btree ("provider", "rating", "book_id");
CREATE INDEX "book_community_ratings_count_book_idx" ON "book_community_ratings" USING btree ("rating_count", "book_id");
CREATE INDEX "book_community_ratings_provider_count_book_idx" ON "book_community_ratings" USING btree ("provider", "rating_count", "book_id");
CREATE INDEX "book_genres_genre_id_idx" ON "book_genres" USING btree ("genre_id");
CREATE INDEX "bm_chapter_count_idx" ON "book_metadata" USING btree ("chapter_count", "book_id");
CREATE INDEX "bm_numbered_chapters_idx" ON "book_metadata" USING btree ("book_id") WHERE numbered_chapter_count >= chapter_count * 0.8 AND chapter_count >= 2;
CREATE INDEX "bm_title_trgm_idx" ON "book_metadata" USING gin ("title" gin_trgm_ops);
CREATE INDEX "bm_title_unaccent_trgm_idx" ON "book_metadata" USING gin (public.bookorbit_unaccent("title") gin_trgm_ops);
CREATE INDEX "bm_title_lower_idx" ON "book_metadata" USING btree (lower("title"));
CREATE INDEX "bm_title_book_id_idx" ON "book_metadata" USING btree ("title", "book_id");
CREATE INDEX "bm_subtitle_unaccent_trgm_idx" ON "book_metadata" USING gin (public.bookorbit_unaccent("subtitle") gin_trgm_ops);
CREATE INDEX "bm_series_trgm_idx" ON "book_metadata" USING gin ("series_name" gin_trgm_ops);
CREATE INDEX "bm_series_unaccent_trgm_idx" ON "book_metadata" USING gin (public.bookorbit_unaccent("series_name") gin_trgm_ops);
CREATE INDEX "bm_series_id_idx" ON "book_metadata" USING btree ("series_id");
CREATE INDEX "bm_chapters_updated_by_idx" ON "book_metadata" USING btree ("chapters_updated_by") WHERE "book_metadata"."chapters_updated_by" is not null;
CREATE INDEX "bm_series_id_order_book_id_idx" ON "book_metadata" USING btree ("series_id", (CASE WHEN "series_unit" IN ('chapter', 'issue') THEN 1 WHEN "series_unit" IS NULL AND "series_index" IS NULL THEN 2 ELSE 0 END), "series_order_date", (ARRAY[split_part("series_volume_index", '.', 1)::numeric, CASE WHEN "series_volume_index" IS NULL THEN NULL WHEN strpos("series_volume_index", '.') = 0 THEN -1::numeric ELSE split_part("series_volume_index", '.', 2)::numeric END]), (CASE WHEN "series_index" IS NULL THEN NULL ELSE ARRAY[split_part("series_index", '.', 1)::numeric, CASE WHEN strpos("series_index", '.') = 0 THEN -1::numeric ELSE split_part("series_index", '.', 2)::numeric END] END), "series_index" COLLATE "C", "book_id");
CREATE INDEX "bm_series_order_sort_idx" ON "book_metadata" USING btree ((CASE WHEN "series_unit" IN ('chapter', 'issue') THEN 1 WHEN "series_unit" IS NULL AND "series_index" IS NULL THEN 2 ELSE 0 END), "series_order_date", (ARRAY[split_part("series_volume_index", '.', 1)::numeric, CASE WHEN "series_volume_index" IS NULL THEN NULL WHEN strpos("series_volume_index", '.') = 0 THEN -1::numeric ELSE split_part("series_volume_index", '.', 2)::numeric END]), (CASE WHEN "series_index" IS NULL THEN NULL ELSE ARRAY[split_part("series_index", '.', 1)::numeric, CASE WHEN strpos("series_index", '.') = 0 THEN -1::numeric ELSE split_part("series_index", '.', 2)::numeric END] END), "series_index" COLLATE "C", "book_id");
CREATE INDEX "bm_series_name_lower_btrim_idx" ON "book_metadata" USING btree (lower(btrim("series_name")));
CREATE INDEX "bm_publisher_trgm_idx" ON "book_metadata" USING gin ("publisher" gin_trgm_ops);
CREATE INDEX "bm_publisher_unaccent_trgm_idx" ON "book_metadata" USING gin (public.bookorbit_unaccent("publisher") gin_trgm_ops);
CREATE INDEX "bm_language_idx" ON "book_metadata" USING btree ("language");
CREATE INDEX "bm_language_trgm_idx" ON "book_metadata" USING gin ("language" gin_trgm_ops);
CREATE INDEX "bm_language_unaccent_trgm_idx" ON "book_metadata" USING gin (public.bookorbit_unaccent("language") gin_trgm_ops);
CREATE INDEX "bm_published_date_idx" ON "book_metadata" USING btree ("published_date");
CREATE INDEX "bm_published_year_idx" ON "book_metadata" USING btree ("published_year");
CREATE INDEX "bm_original_published_year_idx" ON "book_metadata" USING btree ("original_published_year");
CREATE INDEX "bm_page_count_idx" ON "book_metadata" USING btree ("page_count");
CREATE INDEX "bm_published_date_sort_idx" ON "book_metadata" USING btree (coalesce("published_date", make_date("published_year", 1, 1)));
CREATE INDEX "bm_series_name_index_idx" ON "book_metadata" USING btree ("series_name", (CASE WHEN "series_unit" IN ('chapter', 'issue') THEN 1 WHEN "series_unit" IS NULL AND "series_index" IS NULL THEN 2 ELSE 0 END), (CASE WHEN "series_index" IS NULL THEN NULL ELSE ARRAY[split_part("series_index", '.', 1)::numeric, CASE WHEN strpos("series_index", '.') = 0 THEN -1::numeric ELSE split_part("series_index", '.', 2)::numeric END] END), "series_index" COLLATE "C");
CREATE INDEX "bm_isbn10_idx" ON "book_metadata" USING btree ("isbn10");
CREATE INDEX "bm_isbn13_idx" ON "book_metadata" USING btree ("isbn13");
CREATE INDEX "bm_hardcover_id_idx" ON "book_metadata" USING btree ("hardcover_id") WHERE "book_metadata"."hardcover_id" is not null;
CREATE INDEX "bm_open_library_id_idx" ON "book_metadata" USING btree ("open_library_id") WHERE "book_metadata"."open_library_id" is not null;
CREATE INDEX "bm_amazon_id_idx" ON "book_metadata" USING btree ("amazon_id") WHERE "book_metadata"."amazon_id" is not null;
CREATE INDEX "bm_audible_id_idx" ON "book_metadata" USING btree ("audible_id") WHERE "book_metadata"."audible_id" is not null;
CREATE INDEX "bm_google_books_id_idx" ON "book_metadata" USING btree ("google_books_id") WHERE "book_metadata"."google_books_id" is not null;
CREATE INDEX "bm_goodreads_id_idx" ON "book_metadata" USING btree ("goodreads_id") WHERE "book_metadata"."goodreads_id" is not null;
CREATE INDEX "bm_embedding_hnsw_cosine_idx" ON "book_metadata" USING hnsw ("embedding" vector_cosine_ops);
CREATE INDEX "bmfq_status_idx" ON "book_metadata_fetch_queue" USING btree ("status");
CREATE INDEX "bmfq_created_at_idx" ON "book_metadata_fetch_queue" USING btree ("created_at");
CREATE INDEX "bmfq_status_created_book_idx" ON "book_metadata_fetch_queue" USING btree ("status", "created_at", "book_id");
CREATE INDEX "book_provider_ids_provider_external_id_idx" ON "book_provider_ids" USING btree ("provider", "external_id");
CREATE INDEX "book_tags_tag_id_idx" ON "book_tags" USING btree ("tag_id");
CREATE INDEX "clq_status_available_idx" ON "chapter_lookup_queue" USING btree ("status", "available_at");
CREATE INDEX "clq_user_status_idx" ON "chapter_lookup_queue" USING btree ("user_id", "status");
CREATE INDEX "genres_name_trgm_idx" ON "genres" USING gin ("name" gin_trgm_ops);
CREATE INDEX "genres_name_unaccent_trgm_idx" ON "genres" USING gin (public.bookorbit_unaccent("name") gin_trgm_ops);
CREATE INDEX "tags_name_trgm_idx" ON "tags" USING gin ("name" gin_trgm_ops);
CREATE INDEX "tags_name_unaccent_trgm_idx" ON "tags" USING gin (public.bookorbit_unaccent("name") gin_trgm_ops);
CREATE INDEX "book_narrators_narrator_id_idx" ON "book_narrators" USING btree ("narrator_id");
CREATE INDEX "narrators_name_trgm_idx" ON "narrators" USING gin ("name" gin_trgm_ops);
CREATE INDEX "narrators_name_unaccent_trgm_idx" ON "narrators" USING gin (public.bookorbit_unaccent("name") gin_trgm_ops);
CREATE INDEX "narrators_name_normalized_key_idx" ON "narrators" USING btree (lower(btrim(regexp_replace(replace("name", chr(160), ' '), '[[:space:]]+', ' ', 'g'))));
CREATE UNIQUE INDEX "library_dir_scan_state_folder_dir_uidx" ON "library_dir_scan_state" USING btree ("library_folder_id", "dir_path");
CREATE INDEX "library_dir_scan_state_folder_idx" ON "library_dir_scan_state" USING btree ("library_folder_id");
CREATE INDEX "scan_jobs_library_status_idx" ON "scan_jobs" USING btree ("library_id", "status");
CREATE INDEX "scan_jobs_library_started_at_idx" ON "scan_jobs" USING btree ("library_id", "started_at" desc);
CREATE INDEX "scan_jobs_history_idx" ON "scan_jobs" USING btree (coalesce("completed_at", "started_at") desc, "id" desc) WHERE "scan_jobs"."status" in ('completed', 'failed') and not ("scan_jobs"."status" = 'completed' and "scan_jobs"."triggered_by" <> 'manual' and "scan_jobs"."added_count" = 0 and "scan_jobs"."updated_count" = 0 and "scan_jobs"."missing_count" = 0);
CREATE UNIQUE INDEX "annotation_positions_annotation_format_uidx" ON "annotation_positions" USING btree ("annotation_id", "format");
CREATE INDEX "annotation_positions_user_idx" ON "annotation_positions" USING btree ("user_id");
CREATE INDEX "annotation_positions_book_file_id_idx" ON "annotation_positions" USING btree ("book_file_id");
CREATE INDEX "annotation_positions_format_status_idx" ON "annotation_positions" USING btree ("format", "status");
CREATE UNIQUE INDEX "annotation_sync_state_annotation_source_device_uidx" ON "annotation_sync_state" USING btree ("annotation_id", "source", "device_id");
CREATE INDEX "annotation_sync_state_user_source_device_key_idx" ON "annotation_sync_state" USING btree ("user_id", "source", "device_id", "external_key");
CREATE INDEX "annotation_sync_state_user_key_idx" ON "annotation_sync_state" USING btree ("user_id", "external_key");
CREATE INDEX "annotation_sync_state_annotation_id_idx" ON "annotation_sync_state" USING btree ("annotation_id");
CREATE INDEX "annotations_user_id_idx" ON "annotations" USING btree ("user_id");
CREATE INDEX "annotations_user_id_id_idx" ON "annotations" USING btree ("user_id", "id");
CREATE INDEX "annotations_user_book_idx" ON "annotations" USING btree ("user_id", "book_id");
CREATE INDEX "annotations_book_id_idx" ON "annotations" USING btree ("book_id");
CREATE INDEX "annotations_user_book_active_idx" ON "annotations" USING btree ("user_id", "book_id") WHERE "annotations"."deleted_at" is null;
CREATE INDEX "annotations_user_created_active_idx" ON "annotations" USING btree ("user_id", coalesce("source_created_at", "created_at") desc, "id" DESC NULLS LAST) WHERE "annotations"."deleted_at" is null;
CREATE INDEX "annotations_user_book_created_active_idx" ON "annotations" USING btree ("user_id", "book_id", coalesce("source_created_at", "created_at") desc, "id" DESC NULLS LAST) WHERE "annotations"."deleted_at" is null;
CREATE INDEX "amr_book_created_idx" ON "audiobook_manifest_revisions" USING btree ("book_id", "created_at");
CREATE INDEX "abp_user_id_idx" ON "audiobook_progress" USING btree ("user_id");
CREATE INDEX "audiobook_progress_book_id_idx" ON "audiobook_progress" USING btree ("book_id");
CREATE INDEX "audiobook_progress_current_file_id_idx" ON "audiobook_progress" USING btree ("current_file_id");
CREATE UNIQUE INDEX "book_journal_entries_user_client_id_uidx" ON "book_journal_entries" USING btree ("user_id", "client_id");
CREATE INDEX "book_journal_entries_user_book_created_active_idx" ON "book_journal_entries" USING btree ("user_id", "book_id", "created_at") WHERE "book_journal_entries"."deleted_at" is null;
CREATE INDEX "book_journal_entries_book_id_idx" ON "book_journal_entries" USING btree ("book_id");
CREATE UNIQUE INDEX "bookmarks_user_book_client_id_uidx" ON "bookmarks" USING btree ("user_id", "book_id", "client_id");
CREATE INDEX "bookmarks_user_book_idx" ON "bookmarks" USING btree ("user_id", "book_id");
CREATE INDEX "bookmarks_book_id_idx" ON "bookmarks" USING btree ("book_id");
CREATE INDEX "bookmarks_deleted_at_idx" ON "bookmarks" USING btree ("deleted_at") WHERE "bookmarks"."deleted_at" is not null;
CREATE UNIQUE INDEX "bookmarks_user_book_cfi_uidx" ON "bookmarks" USING btree ("user_id", "book_id", "cfi") WHERE "bookmarks"."cfi" is not null;
CREATE UNIQUE INDEX "bookmarks_user_book_pos_uidx" ON "bookmarks" USING btree ("user_id", "book_id", "position_seconds") WHERE "bookmarks"."position_seconds" is not null and "bookmarks"."cfi" is null and "bookmarks"."deleted_at" is null;
CREATE UNIQUE INDEX "bookmarks_user_book_file_page_uidx" ON "bookmarks" USING btree ("user_id", "book_id", "book_file_id", "page_index") WHERE "bookmarks"."page_index" is not null and "bookmarks"."deleted_at" is null;
CREATE UNIQUE INDEX "rdp_user_format_idx" ON "reader_default_preferences" USING btree ("user_id", "format_group");
CREATE UNIQUE INDEX "rp_user_file_idx" ON "reader_preferences" USING btree ("user_id", "book_file_id");
CREATE INDEX "reader_preferences_book_file_id_idx" ON "reader_preferences" USING btree ("book_file_id");
CREATE INDEX "reading_attempts_user_book_idx" ON "reading_attempts" USING btree ("user_id", "book_id", "id");
CREATE INDEX "reading_attempts_book_id_idx" ON "reading_attempts" USING btree ("book_id");
CREATE INDEX "reading_attempts_user_outcome_ended_idx" ON "reading_attempts" USING btree ("user_id", "outcome", "ended_on");
CREATE UNIQUE INDEX "reading_attempts_one_active_uidx" ON "reading_attempts" USING btree ("user_id", "book_id") WHERE "reading_attempts"."outcome" is null and "reading_attempts"."deleted_at" is null;
CREATE UNIQUE INDEX "reading_attempts_external_uidx" ON "reading_attempts" USING btree ("user_id", "external_provider", "external_id") WHERE "reading_attempts"."external_provider" is not null and "reading_attempts"."external_id" is not null;
CREATE INDEX "reading_progress_user_id_idx" ON "reading_progress" USING btree ("user_id");
CREATE INDEX "reading_progress_user_last_read_at_idx" ON "reading_progress" USING btree ("user_id", "last_read_at");
CREATE INDEX "rssc_book_id_idx" ON "reading_session_sync_cursors" USING btree ("book_id");
CREATE UNIQUE INDEX "rs_user_session_id_uidx" ON "reading_sessions" USING btree ("user_id", "session_id");
CREATE INDEX "rs_user_started_at_idx" ON "reading_sessions" USING btree ("user_id", "started_at");
CREATE INDEX "rs_book_file_started_at_idx" ON "reading_sessions" USING btree ("book_file_id", "started_at");
CREATE INDEX "rs_user_book_file_idx" ON "reading_sessions" USING btree ("user_id", "book_file_id");
CREATE INDEX "rs_user_book_started_at_idx" ON "reading_sessions" USING btree ("user_id", "book_id", "started_at");
CREATE INDEX "rs_user_book_source_device_started_idx" ON "reading_sessions" USING btree ("user_id", "book_id", "source", "source_device_key", "started_at");
CREATE INDEX "reading_sessions_book_id_idx" ON "reading_sessions" USING btree ("book_id");
CREATE INDEX "rs_attempt_started_at_idx" ON "reading_sessions" USING btree ("attempt_id", "started_at");
CREATE INDEX "ubn_user_id_idx" ON "user_book_notes" USING btree ("user_id");
CREATE INDEX "ubn_book_id_idx" ON "user_book_notes" USING btree ("book_id");
CREATE INDEX "ubn_book_user_idx" ON "user_book_notes" USING btree ("book_id", "user_id");
CREATE INDEX "ubr_user_id_idx" ON "user_book_ratings" USING btree ("user_id");
CREATE INDEX "ubr_book_id_idx" ON "user_book_ratings" USING btree ("book_id");
CREATE INDEX "ubr_book_user_rating_idx" ON "user_book_ratings" USING btree ("book_id", "user_id");
CREATE INDEX "ubrass_user_id_idx" ON "user_book_read_aloud_sync_settings" USING btree ("user_id");
CREATE INDEX "ubs_user_id_idx" ON "user_book_status" USING btree ("user_id");
CREATE INDEX "ubs_user_status_idx" ON "user_book_status" USING btree ("user_id", "status");
CREATE INDEX "ubs_book_user_idx" ON "user_book_status" USING btree ("book_id", "user_id");
CREATE INDEX "urds_user_day_idx" ON "user_reading_daily_stats" USING btree ("user_id", "day");
CREATE INDEX "user_reading_daily_stats_library_id_idx" ON "user_reading_daily_stats" USING btree ("library_id");
CREATE UNIQUE INDEX "oidc_group_mappings_provider_claim_uidx" ON "oidc_group_mappings" USING btree ("provider_id", "oidc_group_claim");
CREATE UNIQUE INDEX "oidc_identities_provider_subject_uidx" ON "oidc_identities" USING btree ("provider_id", "oidc_subject");
CREATE UNIQUE INDEX "oidc_identities_user_provider_uidx" ON "oidc_identities" USING btree ("user_id", "provider_id");
CREATE UNIQUE INDEX "oidc_identities_issuer_subject_uidx" ON "oidc_identities" USING btree ("oidc_issuer", "oidc_subject");
CREATE INDEX "oidc_identities_user_id_idx" ON "oidc_identities" USING btree ("user_id");
CREATE INDEX "oidc_providers_enabled_order_idx" ON "oidc_providers" USING btree ("enabled", "display_order");
CREATE INDEX "oidc_sessions_user_active_idx" ON "oidc_sessions" USING btree ("user_id") WHERE "oidc_sessions"."revoked" = false;
CREATE INDEX "oidc_sessions_subject_issuer_idx" ON "oidc_sessions" USING btree ("oidc_subject", "oidc_issuer");
CREATE INDEX "oidc_sessions_sid_idx" ON "oidc_sessions" USING btree ("oidc_session_id");
CREATE UNIQUE INDEX "oidc_sessions_session_id_idx" ON "oidc_sessions" USING btree ("session_id");
CREATE INDEX "oidc_sessions_expires_at_idx" ON "oidc_sessions" USING btree ("expires_at");
CREATE INDEX "oidc_sessions_provider_id_idx" ON "oidc_sessions" USING btree ("provider_id");
CREATE INDEX "oidc_states_expires_at_idx" ON "oidc_states" USING btree ("expires_at");
CREATE INDEX "oidc_used_jtis_expires_at_idx" ON "oidc_used_jtis" USING btree ("expires_at");
CREATE UNIQUE INDEX "opds_users_username_lower_uidx" ON "opds_users" USING btree (lower("username"));
CREATE UNIQUE INDEX "kobo_annotation_serves_device_book_uidx" ON "kobo_annotation_serves" USING btree ("device_id", "book_id");
CREATE INDEX "kobo_book_entitlements_user_id_idx" ON "kobo_book_entitlements" USING btree ("user_id");
CREATE INDEX "kobo_book_entitlements_book_id_idx" ON "kobo_book_entitlements" USING btree ("book_id");
CREATE UNIQUE INDEX "kobo_bookmark_links_bookmark_device_uidx" ON "kobo_bookmark_links" USING btree ("bookmark_id", "device_id");
CREATE UNIQUE INDEX "kobo_bookmark_links_device_key_uidx" ON "kobo_bookmark_links" USING btree ("device_id", "external_key");
CREATE INDEX "kobo_bookmark_links_user_device_book_idx" ON "kobo_bookmark_links" USING btree ("user_id", "device_id", "book_id");
CREATE UNIQUE INDEX "kobo_device_deliveries_current_idx" ON "kobo_device_deliveries" USING btree ("user_id", "device_id", "book_id") WHERE "kobo_device_deliveries"."current" = true;
CREATE INDEX "kobo_device_deliveries_device_book_idx" ON "kobo_device_deliveries" USING btree ("user_id", "device_id", "book_id");
CREATE INDEX "kobo_device_entitlement_tombstones_user_entitlement_idx" ON "kobo_device_entitlement_tombstones" USING btree ("user_id", "entitlement_id");
CREATE INDEX "kobo_devices_user_id_idx" ON "kobo_devices" USING btree ("user_id");
CREATE INDEX "kobo_entitlement_tombstones_user_removed_at_idx" ON "kobo_entitlement_tombstones" USING btree ("user_id", "removed_at");
CREATE INDEX "kobo_snapshot_books_book_id_idx" ON "kobo_snapshot_books" USING btree ("book_id");
CREATE INDEX "kobo_snapshot_books_snapshot_synced_book_idx" ON "kobo_snapshot_books" USING btree ("snapshot_id", "synced", "book_id");
CREATE INDEX "kobo_device_library_snapshots_user_id_idx" ON "kobo_device_library_snapshots" USING btree ("user_id");
CREATE INDEX "kobo_reading_states_book_id_idx" ON "kobo_reading_states" USING btree ("book_id");
CREATE INDEX "kobo_device_snapshot_books_book_id_idx" ON "kobo_device_snapshot_books" USING btree ("book_id");
CREATE INDEX "kobo_device_snapshot_books_snapshot_synced_book_idx" ON "kobo_device_snapshot_books" USING btree ("snapshot_id", "synced", "book_id");
CREATE INDEX "kobo_sync_history_user_created_idx" ON "kobo_sync_history" USING btree ("user_id", "created_at");
CREATE INDEX "kobo_sync_history_device_created_idx" ON "kobo_sync_history" USING btree ("device_id", "created_at");
CREATE INDEX "book_dock_files_status_idx" ON "book_dock_files" USING btree ("status");
CREATE INDEX "book_dock_files_target_library_id_idx" ON "book_dock_files" USING btree ("target_library_id");
CREATE INDEX "book_dock_files_uploaded_by_idx" ON "book_dock_files" USING btree ("uploaded_by");
CREATE INDEX "book_dock_files_dock_id_idx" ON "book_dock_files" USING btree ("dock_id");
CREATE INDEX "book_dock_kept_files_dock_id_idx" ON "book_dock_kept_files" USING btree ("dock_id");
CREATE INDEX "book_dock_kept_files_book_id_idx" ON "book_dock_kept_files" USING btree ("book_id");
CREATE INDEX "book_dock_unit_files_dock_file_id_sort_order_idx" ON "book_dock_unit_files" USING btree ("dock_file_id", "sort_order");
CREATE INDEX "book_request_dedupe_aliases_key_idx" ON "book_request_dedupe_aliases" USING btree ("dedupe_key");
CREATE INDEX "book_request_dismissals_user_id_idx" ON "book_request_dismissals" USING btree ("user_id");
CREATE INDEX "book_request_subscribers_user_id_idx" ON "book_request_subscribers" USING btree ("user_id");
CREATE INDEX "book_requests_user_status_idx" ON "book_requests" USING btree ("user_id", "status");
CREATE INDEX "book_requests_status_created_at_idx" ON "book_requests" USING btree ("status", "created_at");
CREATE INDEX "book_requests_target_library_id_idx" ON "book_requests" USING btree ("target_library_id");
CREATE INDEX "book_requests_fulfiller_user_id_idx" ON "book_requests" USING btree ("fulfiller_user_id");
CREATE INDEX "book_requests_created_at_idx" ON "book_requests" USING btree ("created_at");
CREATE INDEX "book_requests_title_idx" ON "book_requests" USING btree ("title");
CREATE INDEX "book_requests_matched_book_user_idx" ON "book_requests" USING btree ("matched_book_id", "user_id") WHERE "book_requests"."matched_book_id" is not null;
CREATE INDEX "book_requests_companion_request_id_idx" ON "book_requests" USING btree ("companion_request_id") WHERE "book_requests"."companion_request_id" is not null;
CREATE INDEX "book_requests_target_book_id_idx" ON "book_requests" USING btree ("target_book_id") WHERE "book_requests"."target_book_id" is not null;
CREATE INDEX "book_requests_self_serve_idx" ON "book_requests" USING btree ("self_serve", "status", "created_at") WHERE "book_requests"."self_serve";
CREATE UNIQUE INDEX "book_requests_active_dedupe_key_uidx" ON "book_requests" USING btree ("dedupe_key") WHERE "book_requests"."status" in ('pending', 'approved', 'searching', 'grabbed', 'downloading', 'importing', 'needs_review');
CREATE INDEX "book_request_downloads_status_idx" ON "book_request_downloads" USING btree ("status");
CREATE INDEX "book_request_downloads_request_latest_idx" ON "book_request_downloads" USING btree ("request_id", "id" DESC NULLS LAST);
CREATE INDEX "book_request_downloads_book_dock_file_id_idx" ON "book_request_downloads" USING btree ("book_dock_file_id");
CREATE UNIQUE INDEX "book_request_downloads_active_hash_uidx" ON "book_request_downloads" USING btree (coalesce("download_client_id", 0), "client_key") WHERE "book_request_downloads"."status" in ('queued', 'downloading', 'completed', 'importing', 'needs_review');
CREATE UNIQUE INDEX "book_request_upload_files_download_path_uidx" ON "book_request_upload_files" USING btree ("download_id", "path");
CREATE UNIQUE INDEX "download_client_path_mappings_client_remote_uidx" ON "download_client_path_mappings" USING btree ("download_client_id", "remote_path");
CREATE UNIQUE INDEX "download_clients_name_lower_uidx" ON "download_clients" USING btree (lower("name"));
CREATE INDEX "download_clients_enabled_priority_idx" ON "download_clients" USING btree ("enabled", "priority");
CREATE UNIQUE INDEX "request_indexers_name_lower_uidx" ON "request_indexers" USING btree (lower("name"));
CREATE UNIQUE INDEX "request_indexers_manager_external_uidx" ON "request_indexers" USING btree ("manager_id", "manager_external_id");
CREATE INDEX "request_indexers_enabled_idx" ON "request_indexers" USING btree ("enabled");
CREATE INDEX "request_indexers_manager_idx" ON "request_indexers" USING btree ("manager_id");
CREATE UNIQUE INDEX "request_indexer_managers_name_lower_uidx" ON "request_indexer_managers" USING btree (lower("name"));
CREATE INDEX "fwl_book_id_written_at_idx" ON "file_write_log" USING btree ("book_id", "written_at");
CREATE INDEX "file_write_log_book_file_id_idx" ON "file_write_log" USING btree ("book_file_id");
CREATE UNIQUE INDEX "email_templates_one_default_per_user_uidx" ON "email_templates" USING btree ("user_id") WHERE "email_templates"."is_default" = true and "email_templates"."user_id" is not null;
CREATE UNIQUE INDEX "email_templates_system_name_unique" ON "email_templates" USING btree ("name") WHERE "email_templates"."user_id" is null;
CREATE UNIQUE INDEX "email_providers_one_default_per_user_uidx" ON "email_providers" USING btree ("user_id") WHERE "email_providers"."is_default" = true and "email_providers"."user_id" is not null;
CREATE UNIQUE INDEX "email_providers_one_system_provider_uidx" ON "email_providers" USING btree ("is_system_provider") WHERE "email_providers"."is_system_provider" = true;
CREATE UNIQUE INDEX "email_recipients_user_email_lower_uidx" ON "email_recipients" USING btree ("user_id", lower("email"));
CREATE UNIQUE INDEX "email_recipients_one_default_per_user_uidx" ON "email_recipients" USING btree ("user_id") WHERE "email_recipients"."is_default" = true;
CREATE INDEX "email_send_log_user_created_at_idx" ON "email_send_log" USING btree ("user_id", "created_at");
CREATE INDEX "email_send_log_book_id_idx" ON "email_send_log" USING btree ("book_id");
CREATE INDEX "email_send_log_book_file_id_idx" ON "email_send_log" USING btree ("book_file_id");
CREATE INDEX "email_send_log_created_at_idx" ON "email_send_log" USING btree ("created_at");
CREATE INDEX "email_send_log_status_next_retry_idx" ON "email_send_log" USING btree ("status", "next_retry_at");
CREATE INDEX "notifications_user_id_idx" ON "notifications" USING btree ("user_id");
CREATE INDEX "notifications_user_unread_idx" ON "notifications" USING btree ("user_id", "read");
CREATE INDEX "notifications_created_at_idx" ON "notifications" USING btree ("created_at");
CREATE INDEX "notifications_user_updated_at_idx" ON "notifications" USING btree ("user_id", "updated_at" DESC NULLS LAST);
CREATE INDEX "notifications_updated_at_idx" ON "notifications" USING btree ("updated_at");
CREATE UNIQUE INDEX "notifications_user_unread_group_key_idx" ON "notifications" USING btree ("user_id", "group_key") WHERE "notifications"."read" = false and "notifications"."group_key" is not null;
CREATE INDEX "dismissed_duplicate_pairs_entity_a_idx" ON "dismissed_duplicate_pairs" USING btree ("entity_type", "entity_id_a");
CREATE INDEX "dismissed_duplicate_pairs_entity_b_idx" ON "dismissed_duplicate_pairs" USING btree ("entity_type", "entity_id_b");
CREATE INDEX "dismissed_inline_pairs_entity_a_idx" ON "dismissed_inline_duplicate_pairs" USING btree ("entity_type", "value_a");
CREATE INDEX "dismissed_inline_pairs_entity_b_idx" ON "dismissed_inline_duplicate_pairs" USING btree ("entity_type", "value_b");
CREATE INDEX "entity_dup_candidates_type_sim_idx" ON "entity_duplicate_candidates" USING btree ("entity_type", "sim_score");
CREATE INDEX "entity_dup_candidates_entity_a_idx" ON "entity_duplicate_candidates" USING btree ("entity_type", "entity_id_a");
CREATE INDEX "entity_dup_candidates_entity_b_idx" ON "entity_duplicate_candidates" USING btree ("entity_type", "entity_id_b");
CREATE UNIQUE INDEX "sf_hash_uidx" ON "server_fonts" USING btree ("file_hash");
CREATE UNIQUE INDEX "sf_family_weight_style_uidx" ON "server_fonts" USING btree ("family_name", "weight", "style");
CREATE UNIQUE INDEX "uf_user_hash_uidx" ON "user_fonts" USING btree ("user_id", "file_hash");
CREATE UNIQUE INDEX "uf_user_family_weight_style_uidx" ON "user_fonts" USING btree ("user_id", "family_name", "weight", "style");
CREATE UNIQUE INDEX "book_file_chapters_book_file_id_chapter_index_uidx" ON "book_file_chapters" USING btree ("book_file_id", "chapter_index");
CREATE INDEX "book_file_chapters_book_file_id_idx" ON "book_file_chapters" USING btree ("book_file_id");
CREATE UNIQUE INDEX "book_file_hash_history_book_file_id_file_hash_idx" ON "book_file_hash_history" USING btree ("book_file_id", "file_hash");
CREATE INDEX "book_file_hash_history_file_hash_idx" ON "book_file_hash_history" USING btree ("file_hash");
CREATE UNIQUE INDEX "koreader_book_hash_links_user_hash_uidx" ON "koreader_book_hash_links" USING btree ("user_id", "hash");
CREATE INDEX "koreader_book_hash_links_user_updated_idx" ON "koreader_book_hash_links" USING btree ("user_id", "updated_at" desc);
CREATE INDEX "koreader_book_hash_links_book_file_id_idx" ON "koreader_book_hash_links" USING btree ("book_file_id");
CREATE UNIQUE INDEX "koreader_bookmark_links_bookmark_device_uidx" ON "koreader_bookmark_links" USING btree ("bookmark_id", "device_id");
CREATE INDEX "koreader_bookmark_links_user_device_key_idx" ON "koreader_bookmark_links" USING btree ("user_id", "device_id", "koreader_key");
CREATE INDEX "koreader_bookmark_links_user_device_idx" ON "koreader_bookmark_links" USING btree ("user_id", "device_id");
CREATE INDEX "koreader_bookmark_links_bookmark_id_idx" ON "koreader_bookmark_links" USING btree ("bookmark_id");
CREATE UNIQUE INDEX "koreader_device_progress_book_user_device_uidx" ON "koreader_device_progress" USING btree ("book_file_id", "user_id", "device", "device_id") WHERE "koreader_device_progress"."orphaned" = false;
CREATE INDEX "koreader_device_progress_orphaned_hash_idx" ON "koreader_device_progress" USING btree ("orphaned_hash") WHERE "koreader_device_progress"."orphaned" = true;
CREATE INDEX "koreader_device_progress_user_updated_at_idx" ON "koreader_device_progress" USING btree ("user_id", "updated_at");
CREATE INDEX "koreader_device_progress_book_file_id_idx" ON "koreader_device_progress" USING btree ("book_file_id") WHERE "koreader_device_progress"."book_file_id" is not null;
CREATE INDEX "koreader_device_retirements_user_id_idx" ON "koreader_device_retirements" USING btree ("user_id");
CREATE INDEX "koreader_device_settings_user_id_idx" ON "koreader_device_settings" USING btree ("user_id");
CREATE INDEX "kds_user_id_idx" ON "koreader_device_sweeps" USING btree ("user_id");
CREATE UNIQUE INDEX "kps_user_file_device_page_start_uidx" ON "koreader_page_stats" USING btree ("user_id", "book_file_id", "device_id", "page", "start_time");
CREATE INDEX "kps_user_file_device_start_idx" ON "koreader_page_stats" USING btree ("user_id", "book_file_id", "device_id", "start_time");
CREATE INDEX "kps_user_file_page_start_idx" ON "koreader_page_stats" USING btree ("user_id", "book_file_id", "page", "start_time");
CREATE INDEX "kps_user_id_idx" ON "koreader_page_stats" USING btree ("user_id");
CREATE INDEX "koreader_page_stats_book_file_id_idx" ON "koreader_page_stats" USING btree ("book_file_id");
CREATE INDEX "koreader_progress_resets_book_file_id_idx" ON "koreader_progress_resets" USING btree ("book_file_id");
CREATE INDEX "kst_user_file_device_start_idx" ON "koreader_session_tombstones" USING btree ("user_id", "book_file_id", "device_key", "start_time");
CREATE INDEX "koreader_session_tombstones_book_file_id_idx" ON "koreader_session_tombstones" USING btree ("book_file_id");
CREATE INDEX "koreader_unmatched_book_devices_user_device_idx" ON "koreader_unmatched_book_devices" USING btree ("user_id", "device_id");
CREATE INDEX "koreader_unmatched_books_user_seen_idx" ON "koreader_unmatched_books" USING btree ("user_id", "last_seen_at" desc);
CREATE UNIQUE INDEX "koreader_users_user_id_uidx" ON "koreader_users" USING btree ("user_id");
CREATE UNIQUE INDEX "koreader_users_username_uidx" ON "koreader_users" USING btree ("username");
CREATE INDEX "achievements_category_sort_idx" ON "achievements" USING btree ("category", "sort_order");
CREATE INDEX "achievements_group_key_idx" ON "achievements" USING btree ("group_key");
CREATE UNIQUE INDEX "user_achievements_user_key_uidx" ON "user_achievements" USING btree ("user_id", "achievement_key");
CREATE INDEX "user_achievements_user_id_idx" ON "user_achievements" USING btree ("user_id");
CREATE INDEX "user_achievements_user_awarded_at_idx" ON "user_achievements" USING btree ("user_id", "awarded_at");
CREATE INDEX "user_achievements_pending_celebration_idx" ON "user_achievements" USING btree ("user_id", "celebrated_at", "awarded_at");
CREATE UNIQUE INDEX "user_achievements_celebration_claim_uidx" ON "user_achievements" USING btree ("celebration_claim_id");
CREATE INDEX "hardcover_book_state_book_id_idx" ON "hardcover_book_state" USING btree ("book_id");
CREATE INDEX "read_aloud_job_events_job_idx" ON "read_aloud_job_events" USING btree ("job_id", "id");
CREATE UNIQUE INDEX "read_aloud_jobs_active_book_uidx" ON "read_aloud_jobs" USING btree ("book_id") WHERE "read_aloud_jobs"."status" in ('queued', 'processing', 'awaiting_review');
CREATE INDEX "read_aloud_jobs_due_idx" ON "read_aloud_jobs" USING btree ("status", "next_attempt_at", "created_at");
CREATE INDEX "read_aloud_jobs_book_updated_idx" ON "read_aloud_jobs" USING btree ("book_id", "updated_at" desc);
CREATE INDEX "read_aloud_jobs_user_updated_idx" ON "read_aloud_jobs" USING btree ("requested_by_user_id", "updated_at" desc);
CREATE INDEX "read_aloud_jobs_output_file_idx" ON "read_aloud_jobs" USING btree ("output_file_id");
CREATE INDEX "read_aloud_jobs_replace_file_idx" ON "read_aloud_jobs" USING btree ("replace_file_id");
CREATE INDEX "read_aloud_jobs_user_started_idx" ON "read_aloud_jobs" USING btree ("requested_by_user_id", "started_at" desc);
CREATE INDEX "read_aloud_jobs_user_lane_idx" ON "read_aloud_jobs" USING btree ("requested_by_user_id", "user_order") WHERE "read_aloud_jobs"."status" = 'queued';
CREATE INDEX "read_aloud_jobs_finish_idx" ON "read_aloud_jobs" USING btree (coalesce("completed_at", "updated_at") desc, "id" desc) WHERE "read_aloud_jobs"."status" in ('completed', 'completed_with_warnings', 'failed', 'cancelled');
CREATE INDEX "read_aloud_jobs_user_finish_idx" ON "read_aloud_jobs" USING btree ("requested_by_user_id", coalesce("completed_at", "updated_at") desc, "id" desc) WHERE "read_aloud_jobs"."status" in ('completed', 'completed_with_warnings', 'failed', 'cancelled');
CREATE INDEX "storygraph_book_state_book_id_idx" ON "storygraph_book_state" USING btree ("book_id");
CREATE INDEX "storygraph_book_state_user_sync_override_idx" ON "storygraph_book_state" USING btree ("user_id", "sync_override", "book_id");
CREATE INDEX "storygraph_book_state_user_sync_error_idx" ON "storygraph_book_state" USING btree ("user_id", "book_id") WHERE "storygraph_book_state"."sync_error" is not null;
CREATE INDEX "shared_insight_view_subject_created_idx" ON "shared_reading_insight_view_sessions" USING btree ("subject_user_id", "created_at");
CREATE INDEX "shared_insight_view_expires_idx" ON "shared_reading_insight_view_sessions" USING btree ("expires_at");
CREATE UNIQUE INDEX "up_user_category_idx" ON "user_preferences" USING btree ("user_id", "category");
CREATE UNIQUE INDEX "tts_book_prefs_user_book_uidx" ON "tts_book_preferences" USING btree ("user_id", "book_id");
CREATE UNIQUE INDEX "tts_reading_pos_user_file_uidx" ON "tts_reading_position" USING btree ("user_id", "book_file_id");
CREATE UNIQUE INDEX "tts_user_prefs_user_uidx" ON "tts_user_preferences" USING btree ("user_id");
CREATE UNIQUE INDEX "upload_sessions_user_idempotency_uidx" ON "upload_sessions" USING btree ("user_id", "idempotency_key");
CREATE INDEX "upload_sessions_user_created_idx" ON "upload_sessions" USING btree ("user_id", "created_at" desc);
CREATE INDEX "upload_sessions_status_expires_idx" ON "upload_sessions" USING btree ("status", "expires_at");
CREATE INDEX "upload_sessions_target_request_file_idx" ON "upload_sessions" USING btree ("target_request_file_id");
CREATE INDEX "provider_metadata_cache_ns_provider_fetched_idx" ON "provider_metadata_cache" USING btree ("namespace", "provider", "fetched_at");
CREATE INDEX "provider_metadata_cache_last_accessed_idx" ON "provider_metadata_cache" USING btree ("last_accessed_at");
CREATE UNIQUE INDEX "metadata_http_providers_key_uq" ON "metadata_http_providers" USING btree ("key");
CREATE INDEX "delivery_artifacts_owner_file_idx" ON "delivery_artifacts" USING btree ("user_id", "book_file_id");
CREATE INDEX "story_edits_user_book_revision_idx" ON "story_edits" USING btree ("user_id", "book_id", "revision");
CREATE INDEX "story_edits_book_id_idx" ON "story_edits" USING btree ("book_id");
CREATE UNIQUE INDEX "ai_answer_cache_key_uidx" ON "ai_answer_cache" USING btree ("key_hash");
CREATE INDEX "ai_answer_cache_accessed_idx" ON "ai_answer_cache" USING btree ("last_accessed_at");
CREATE INDEX "ai_budget_reservations_month_idx" ON "ai_budget_reservations" USING btree ("month", "feature");
CREATE UNIQUE INDEX "ai_connections_name_lower_uidx" ON "ai_connections" USING btree (lower("name"));
CREATE INDEX "ai_quota_waits_until_idx" ON "ai_quota_waits" USING btree ("until");
CREATE INDEX "ai_usage_month_feature_idx" ON "ai_usage" USING btree ("month", "feature");
CREATE INDEX "ai_usage_month_feature_user_idx" ON "ai_usage" USING btree ("month", "feature", "user_id") WHERE "ai_usage"."user_id" is not null;
CREATE INDEX "ai_usage_at_idx" ON "ai_usage" USING btree ("at");
CREATE INDEX "ai_usage_job_idx" ON "ai_usage" USING btree ("job_id") WHERE "ai_usage"."job_id" is not null;
CREATE UNIQUE INDEX "ai_usage_monthly_key_uidx" ON "ai_usage_monthly" USING btree ("month", "feature", "slot", "model", coalesce("connection_id", 0));
CREATE UNIQUE INDEX "ai_artifacts_subject_uidx" ON "ai_artifacts" USING btree ("feature", "subject_key");
CREATE INDEX "ai_artifacts_job_idx" ON "ai_artifacts" USING btree ("job_id");
CREATE INDEX "ai_artifacts_copy_of_idx" ON "ai_artifacts" USING btree ("feature", "copy_of") WHERE "ai_artifacts"."copy_of" is not null;
CREATE INDEX "ai_job_events_job_idx" ON "ai_job_events" USING btree ("job_id", "id");
CREATE UNIQUE INDEX "ai_job_steps_unit_uidx" ON "ai_job_steps" USING btree ("feature", "subject_key", "step", "unit", "fingerprint");
CREATE INDEX "ai_job_steps_subject_generation_idx" ON "ai_job_steps" USING btree ("feature", "subject_key", "generation");
CREATE INDEX "ai_job_steps_used_at_idx" ON "ai_job_steps" USING btree ("used_at");
CREATE INDEX "ai_job_steps_job_idx" ON "ai_job_steps" USING btree ("job_id");
CREATE UNIQUE INDEX "ai_jobs_unfinished_subject_uidx" ON "ai_jobs" USING btree ("feature", "subject_key") WHERE "ai_jobs"."status" in ('queued', 'running', 'paused');
CREATE INDEX "ai_jobs_due_idx" ON "ai_jobs" USING btree ("status", "next_attempt_at", "created_at");
CREATE INDEX "ai_jobs_subject_created_idx" ON "ai_jobs" USING btree ("feature", "subject_key", "created_at" desc);
CREATE INDEX "ai_jobs_requested_by_idx" ON "ai_jobs" USING btree ("requested_by");
CREATE INDEX "ai_jobs_queue_order_idx" ON "ai_jobs" USING btree ("feature", "priority" desc, "next_attempt_at", "created_at") WHERE "ai_jobs"."status" = 'queued';
CREATE INDEX "ai_jobs_finished_idx" ON "ai_jobs" USING btree ("finished_at" desc);
CREATE INDEX "ai_jobs_feature_finish_idx" ON "ai_jobs" USING btree ("feature", coalesce("finished_at", "updated_at") desc, "id" desc) WHERE "ai_jobs"."status" in ('completed', 'failed', 'cancelled');
CREATE INDEX "ai_step_timings_key_idx" ON "ai_step_timings" USING btree ("feature", "connection_id", "model", "step", "created_at" desc);
CREATE INDEX "book_file_texts_text_key_idx" ON "book_file_texts" USING btree ("text_key");
CREATE INDEX "book_file_texts_extraction_version_idx" ON "book_file_texts" USING btree ("extraction_version");
CREATE INDEX "book_file_texts_sketch_idx" ON "book_file_texts" USING gin ("sketch");
CREATE INDEX "story_guide_import_batches_user_idx" ON "story_guide_import_batches" USING btree ("user_id");
CREATE INDEX "story_guide_import_batches_open_idx" ON "story_guide_import_batches" USING btree ("created_at") WHERE "story_guide_import_batches"."finished_at" is null;
CREATE UNIQUE INDEX "story_guide_imports_open_uidx" ON "story_guide_imports" USING btree ("user_id", "file_sha256", "book_id") WHERE "story_guide_imports"."status" in ('checking', 'choose');
CREATE UNIQUE INDEX "story_guide_imports_any_book_uidx" ON "story_guide_imports" USING btree ("user_id", "file_sha256") WHERE "story_guide_imports"."any_book" and "story_guide_imports"."status" in ('checking', 'choose', 'waiting');
CREATE INDEX "story_guide_imports_status_idx" ON "story_guide_imports" USING btree ("status", "id");
CREATE INDEX "story_guide_imports_user_idx" ON "story_guide_imports" USING btree ("user_id", "status", "id");
CREATE INDEX "story_guide_imports_batch_idx" ON "story_guide_imports" USING btree ("batch_id");
CREATE INDEX "story_guide_imports_book_idx" ON "story_guide_imports" USING btree ("book_id");
CREATE INDEX "story_guide_imports_file_idx" ON "story_guide_imports" USING btree ("file_id");
CREATE INDEX "story_guide_imports_text_idx" ON "story_guide_imports" USING btree ("text_key");
CREATE INDEX "story_guide_matches_source_idx" ON "story_guide_matches" USING btree ("source_key");
CREATE INDEX "story_guide_matches_chosen_by_idx" ON "story_guide_matches" USING btree ("chosen_by");
CREATE INDEX "story_guide_previous_expires_idx" ON "story_guide_previous" USING btree ("expires_at");
CREATE INDEX "story_guide_previous_job_idx" ON "story_guide_previous" USING btree ("job_id");
CREATE INDEX "story_guide_prints_sketch_idx" ON "story_guide_prints" USING gin ("sketch");
CREATE INDEX "story_guide_prints_candidates_idx" ON "story_guide_prints" USING btree ("candidates_at");
CREATE INDEX "story_guide_fixes_text_revision_idx" ON "story_guide_fixes" USING btree ("text_key", "revision");
CREATE INDEX "story_guide_fixes_tombstone_idx" ON "story_guide_fixes" USING btree ("updated_at") WHERE "story_guide_fixes"."deleted";
CREATE INDEX "story_guide_fixes_updated_by_idx" ON "story_guide_fixes" USING btree ("updated_by");

-- Drizzle also creates a separate migration ledger (runtime infrastructure, not part of snapshot).
CREATE SCHEMA IF NOT EXISTS drizzle;
CREATE TABLE IF NOT EXISTS drizzle.__drizzle_migrations (id serial PRIMARY KEY, hash text NOT NULL, created_at bigint);
