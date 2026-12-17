# ADR 0003: Secrets delivery

Secret values are stored in AWS Secrets Manager and were delivered to Kubernetes through an SSM-based sync using the node instance role. This avoids long-lived AWS keys in the repository and on the nodes. Persistent External Secrets Operator synchronization and secret rotation have not been verified; they remain follow-up work.
