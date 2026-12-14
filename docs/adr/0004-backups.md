# ADR 0004: PostgreSQL backup strategy

The app uses a daily CronJob at `35 4 * * *` UTC. `pg_dump` is gzip-compressed and uploaded using the node IAM role to encrypted, versioned S3. Lifecycle expiration is 30 days. Restore is tested by deleting and recovering a test record.
