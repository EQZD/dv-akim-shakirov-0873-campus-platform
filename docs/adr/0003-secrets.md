# ADR 0003: Secrets delivery

Secret values are stored in AWS Secrets Manager and delivered to Kubernetes through an SSM-based sync using the node instance role. This avoids long-lived AWS keys in the repository and on the nodes. A GitHub Actions workflow uses OIDC and SSM to rotate `SECRET_KEY` weekly, synchronize the Kubernetes Secret, restart the app, and verify readiness. Manual rotation and readiness have been verified; capture a successful scheduled run after this workflow is merged.
