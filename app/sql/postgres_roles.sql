-- Provision PostgreSQL roles and grant the application only DML privileges.
-- Run as a PostgreSQL superuser against campus. Supply passwords via psql
-- variables from a secure prompt/secret manager; never commit their values.

-- Enforce a password policy on the server too (PostgreSQL has no built-in
-- length rule: use the passwordcheck module, or check before you set it).
SET password_encryption = 'scram-sha-256';

-- Run once for a new cluster. Role passwords are managed and rotated outside
-- this script; use ALTER ROLE ... PASSWORD through the secret provisioning
-- process for existing roles.
CREATE ROLE admin LOGIN;
CREATE ROLE app_rw LOGIN CONNECTION LIMIT 50;
CREATE ROLE app_ro LOGIN CONNECTION LIMIT 10;

REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO admin, app_rw, app_ro;

-- PostgreSQL 15+ no longer lets PUBLIC create objects in "public".
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE, CREATE ON SCHEMA public TO admin;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

-- Schema changes belong to admin. Run migrations/create tables as admin,
-- then grant the runtime role data access. Existing app_rw-owned objects must
-- be transferred explicitly (see migration note below); grants alone do not
-- remove ownership privileges.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;

-- Explicit ownership for reviewed application objects; never use REASSIGN OWNED
-- for a runtime role. IF EXISTS also makes this safe before first migration.
ALTER TABLE IF EXISTS public.papers OWNER TO admin;
ALTER SEQUENCE IF EXISTS public.papers_id_seq OWNER TO admin;
REVOKE CREATE ON SCHEMA public FROM app_rw;

-- Objects created later by admin inherit runtime/read-only access.
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT SELECT ON TABLES TO app_ro;

-- Existing database migration: after a verified backup and ownership audit,
-- this file explicitly transfers only papers and its sequence to admin. Add
-- other reviewed application objects individually; do not reassign the entire
-- runtime role.
