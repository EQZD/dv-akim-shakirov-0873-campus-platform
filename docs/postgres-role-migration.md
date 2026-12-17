# PostgreSQL role migration and verification

The application runs as `app_rw`; schema changes belong to `admin`. The
Kubernetes manifest sets `DB_AUTO_CREATE=no`, and the role SQL example defines
the target grants. PostgreSQL does not execute the SQL in the ConfigMap
automatically.

## Before changing a running database

1. Confirm the latest scheduled backup succeeded and restore it into a separate
   empty database with `ops/restore.sh`. Set `RESTORE_DB_URL` to that test
   database and pass both the S3 object URI and the expected database name. The
   script refuses the `campus` database, verifies the URL's database name, and
   stops if the `public` schema is not empty. Keep the restore output as
   evidence.
2. Inspect current role membership and object ownership. Do not transfer
   ownership until every object owned by `app_rw` has been reviewed.
3. Run the migration in a maintenance window, connected as a database
   superuser. `REASSIGN OWNED BY app_rw TO admin` affects every object owned by
   `app_rw` in the current database, not only `public.papers`.
4. Apply the grants and default privileges from `app/sql/postgres_roles.sql`.
   That script is for a new role setup; `CREATE ROLE` statements are not
   idempotent. For already existing roles, apply only the grants after the
   ownership transfer. Passwords must be provisioned separately from the
   secret manager.
5. Restart/roll out the application, confirm its pods are Ready, and run the
   read-only privilege audit below.

Do not use `REASSIGN OWNED` until the backup restore has been proven and the
objects it will affect have been reviewed. It is intentionally not run by app
startup, Kubernetes, or CI.

## Verify least privilege

Run the audit as a PostgreSQL superuser, connected to `campus`:

```sh
psql --no-password --set ON_ERROR_STOP=1 "$ADMIN_DB_URL" \
  --file ops/check-postgres-privileges.sql
```

It prints each expected privilege and exits with an error if any check fails.
The audit proves `app_rw` has DML on `papers`, lacks schema `CREATE`, does not
own the table or inherit its owner's role, and `app_ro` has SELECT but not
INSERT. Since PostgreSQL DROP permission follows table ownership, these checks
establish that `app_rw` cannot drop `papers`.

Capture the audit output with secret values hidden, plus Kubernetes pod status
and `/readyz` after the migration. Do not claim the database criterion is
complete until the live checks pass.
