# ADR 0003: Secrets delivery

Secret values live in AWS Secrets Manager. External Secrets Operator materializes only the required Kubernetes Secret keys. Git, images and manifests contain no secret values. Rotation is picked up by the operator refresh interval.
