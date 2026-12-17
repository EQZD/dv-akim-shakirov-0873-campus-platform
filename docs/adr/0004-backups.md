# ADR 0004: PostgreSQL backup strategy

The app uses a daily CronJob at `35 4 * * *` UTC. `pg_dump` is gzip-compressed and uploaded using the node IAM role to encrypted, versioned S3. Lifecycle expiration is 30 days. A previous restore attempt was partial because the PostgreSQL client major version did not match the server; a clean restore into an isolated empty database is still required and is not claimed as complete.
