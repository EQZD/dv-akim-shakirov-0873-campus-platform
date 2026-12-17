# Evidence and screenshot checklist

Capture the terminal or browser only after each check succeeds. Keep passwords,
tokens, kubeconfig contents, private keys, and secret values out of every capture.

## Screenshots to collect

1. **Application and health** — browser showing the public app URL, plus terminal
   output from `/healthz` and `/readyz` with HTTP 200.
2. **Cluster** — `kubectl get nodes -o wide`, deployments/pods/services/ingress,
   PVC, and HPA in the project namespace. Do not show Secret data.
3. **Network** — AWS VPC/subnet view showing the variant CIDR and public/private
   subnets; EC2 instances with private addresses; failed PostgreSQL connection
   from outside the VPC.
4. **Registry and pipeline** — ECR image with its git SHA tag and GitHub Actions
   successful PR CI and main deployment runs.
5. **Grafana** — dashboard overview with time range visible, request rate,
   latency, papers count, and database/exporter status. The supplied screenshot
   already covers this. Add a view of the 5xx panel if/when added.
6. **Prometheus** — Targets page showing app and PostgreSQL exporter `UP`; Alerts
   page showing rules; a deliberately triggered alert in `FIRING` after its full
   `for` interval, followed by recovery.
7. **CloudWatch logs** — log group and 30-day retention, Fluent Bit log streams,
   and Logs Insights output matching one request ID. Redact IDs if they contain
   personal data.
8. **Backup/restore** — S3 object listing with timestamp; terminal showing a
   clean restore into a separate empty test database/schema and a query proving
   restored data.
9. **HPA** — before/during/after load output showing replicas increase and later
   return to baseline. Keep request rate and HPA output visible together if
   possible.
10. **Rollout/rollback** — successful `kubectl rollout status`, rollback
    command/output, and app health check after rollback.
11. **Node failure drill** — node cordoned/drained or agent stopped, pods
    rescheduled, and app health still returning 200; also show node recovery.
12. **Database roles and policy** — SQL/psql output proving `app_ro` cannot
    INSERT and `app_rw` cannot DROP; weak-password rejection and strong-password
    acceptance. Do not display passwords themselves.
13. **Secret rotation** — Secrets Manager metadata/version without values, the
    rotation/sync result, and successful app readiness after rotation.
14. **GitHub workflow** — branch protection/required check, a security gate
    blocking a PR and its fix, merged PR list, and at least three Releases.
15. **Cost and teardown** — current calculator estimate; only after all evidence
    is saved, capture the full successful `terraform destroy` output.

## Suggested capture flow

Use descriptive names such as `01-app-health.png`, `02-cluster.png`, and save
them under `evidence/`. The directory is git-ignored; attach the images to the
submitted PDF/report separately. Capture screens at readable zoom and include
the relevant URL, command, or AWS region, without exposing secret material.

Do not run destructive tests (database drop/restore, node termination, or
`terraform destroy`) until the user is ready to execute them and the prior
screenshots/evidence have been saved. For restore validation, use a separate
empty test database rather than the live application database.
