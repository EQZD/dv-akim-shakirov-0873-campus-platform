-- Provision PostgreSQL roles and grant the application only DML privileges.
-- Run as a PostgreSQL superuser against campus. Supply passwords via psql
-- variables from a secure prompt/secret manager; never commit their values.

-- Enforce a password policy on the server too (PostgreSQL has no built-in
-- length rule: use the passwordcheck module, or check before you set it).
SET password_encryption = 'scram-sha-256';

CREATE ROLE admin   LOGIN PASSWORD :admin_pw CREATEROLE;
CREATE ROLE app_rw  LOGIN PASSWORD :rw_pw   CONNECTION LIMIT 50;
CREATE ROLE app_ro  LOGIN PASSWORD :ro_pw   CONNECTION LIMIT 10;

REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO admin, app_rw, app_ro;

-- PostgreSQL 15+ no longer lets PUBLIC create objects in "public".
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE, CREATE ON SCHEMA public TO admin;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

-- Schema changes belong to admin. Run migrations/create tables as admin,
-- then grant the runtime role data access. app_rw must not own these objects.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;

-- Objects created later by admin inherit runtime/read-only access.
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public
  GRANT SELECT ON TABLES TO app_ro;

-- For an existing database, run as superuser after taking a backup. This
-- transfers current public-schema objects to admin before removing app_rw's
-- ownership. It is intentionally not automated by application startup.
-- REASSIGN OWNED BY app_rw TO admin;
