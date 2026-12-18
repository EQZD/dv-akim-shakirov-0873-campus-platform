# CSS4003 DevOps 2 вЂ” Final Project Report

**Student:** Akim Shakirov
**Repository:** [EQZD/dv-akim-shakirov-0873-campus-platform](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform)
**Release commit:** `4ef0245a3b853b7b45a6ec7de1dc03d74ea225a8` (merge commit for release `v1.3.0`)
**Cloud track:** AWS account, `eu-central-1`
**Live URL:** `http://3.79.148.77/` (verify before presentation)

**Latest availability check (18 December 2026, 00:44 UTC):** `/healthz`, `/readyz`, and `/api/papers` returned HTTP 200; readiness reported database and storage healthy. [Current command output](evidence/live-health-20261218.txt)

> Evidence status: screenshots and command output are stored under [`evidence/`](evidence/README.md) and linked below. The evidence folder is git-ignored, so submit it alongside the report or as a separate archive. Remaining checks are marked explicitly; no unverified result is claimed as complete.

## 0. My variant

| Field | My value | Where applied |
|---|---|---|
| theme | Conference papers | `app/`, `terraform/`, `k8s/` |
| resource_prefix | `dv-akim-shakirov-0873` | Terraform and AWS resource names |
| vpc_cidr | `10.76.0.0/16` | Terraform VPC; evidence `evidence/aws-vpc-overview.png`, `evidence/aws-vpc-subnets.png` |
| db_engine | PostgreSQL 16, self-hosted | Kubernetes StatefulSet |
| clickhouse_required | no | Variant file `personalvariant.txt` |
| cluster | k3s, 2 nodes | one server and one agent EC2 |
| logging_stack | CloudWatch Logs via Fluent Bit | `/aws/k3s/dv-akim-shakirov-0873` |
| password_min_length | 16 | application configuration and policy check |
| password_require_symbol | no | application configuration and policy check |
| hpa_cpu_target | 60% | Kubernetes HPA |
| alert_error_rate_pct | 1% | Prometheus rules |
| alert_p95_ms | 300 ms | Prometheus rules |
| backup_cron_utc | `35 4 * * *` | PostgreSQL backup CronJob |
| backup_retention_days | 30 | S3 lifecycle policy |

## 1. Architecture

[Architecture diagram](architecture.png)

```mermaid
flowchart LR
  U[Users] --> I[Public ingress / Traefik]
  I --> A[Conference papers app, 2+ pods]
  A --> P[(PostgreSQL 16 StatefulSet + PVC)]
  A --> S3[(S3 attachments / backups)]
  A --> PR[Prometheus]
  PR --> G[Grafana]
  N[k3s server + private agent] --> FB[Fluent Bit]
  FB --> CW[CloudWatch Logs]
  TF[Terraform] --> V[AWS VPC, EC2, ECR, S3, IAM, Secrets Manager]
  CI[GitHub Actions] --> ECR[ECR image tagged by SHA]
  ECR --> A
```

Terraform provisions a VPC with public and private subnets, a NAT instance, security groups, IAM instance profile, two EC2 k3s nodes, ECR, S3, Secrets Manager and a CloudWatch log group. The application runs in Kubernetes with a Service, Traefik ingress, HPA and backup CronJob. PostgreSQL runs as a StatefulSet with a local-path PVC on the private agent node; no public database endpoint is configured. Managed RDS and NAT Gateway are not used.

## 2. Linux operations

Scripts: [`ops/backup.sh`](ops/backup.sh), [`ops/restore.sh`](ops/restore.sh), [`ops/healthcheck.sh`](ops/healthcheck.sh).
Schedule: Kubernetes CronJob at `35 4 * * *` UTC; see `k8s/`.
VM bootstrap: Terraform EC2 user data/cloud-init configuration.

Evidence: the Kubernetes CronJob uses `35 4 * * *` UTC. On 18 December, a fresh dump was created with `pg_dump 16.16` at `postgres/20261217T225928Z.sql.gz`, then `ops/restore.sh` restored it into a new empty PostgreSQL 16 database `restore_validation_20261218`. The post-restore query found 0 rows in `papers` and 1 row in `restore_probe`; application readiness remained true. An older dump from the CronJob image failed on PostgreSQL 16 due to `transaction_timeout`, so successful proof uses the fresh version-matched backup. [Successful restore and row-count evidence](evidence/restore-success-20261218.png) · [restore command output](evidence/restore-test-20261218.json) · [row-count query](evidence/restore-row-verification-20261218.json) · [backup output](evidence/backup-client16-20261218.json).

## 3. Git workflow

**Branch protection:** [screenshot](evidence/github-branch-protection-main.png) shows a rule matching `main`, requiring pull requests, one approval, and status checks before merging. The required-check names appear on the [PR #8 Checks tab](evidence/github-pr8-checks-merged.png).
**PRs:** PRs #8 through #17 are merged. Current count: 10; the rubric requirement is met.
**Releases:** [`v1.0.0`](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.0.0), [`v1.1.0`](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.1.0), and [`v1.3.0`](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.3.0) are published. The `v1.3.0` production deployment and release workflow succeeded on 18 December 2026.

Evidence: [v1.1.0 deployment](evidence/github-actions-deploy-v1-1-0.png) · [v1.3.0 workflow screenshot](evidence/github-actions-deploy-v1-3-0.png) · [v1.3.0 release screenshot](evidence/github-release-v1-3-0.png) · [workflow run](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/actions/runs/50199303231) · [release page](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.3.0).

**Conventional commits:** project commits use conventional prefixes.
**gitleaks:** a local full-history scan on 18 December 2026 scanned 36 commits and found no leaks. [Scan output](evidence/gitleaks-full-history-20261218.txt). CI also runs Gitleaks on pull requests.
PR #8 checks passed before merge: `test`, `security`, `container`, and `iac` (4/4 successful). The security summary reported “No leaks detected”. Branch protection requires pull requests, one approval, and status checks. Evidence links:

**Branch protection for `main`:**

[Branch protection rule for main](evidence/github-branch-protection-main.png)

**PR #8 merged after review:**

[Merged PR #8 with approving reviewer](evidence/github-pr8-merged-review.png)

**All four required CI jobs passed:**

[PR #8 checks: test, security, container, and iac](evidence/github-pr8-checks-merged.png)

**Actions run and security summary:**

[GitHub Actions CI summary](evidence/github-pr8-actions.png)

**Repository PR list and release count:**

[Pull request list](evidence/github-pull-requests.png)

[Repository overview showing release](evidence/github-repository-release.png)

## 4. Cloud and network

Live check on 18 December 2026: the app URL returned HTTP 200, `/healthz` returned `{"status":"ok"}`, and `/readyz` returned `ready=true`, `db=true`, `storage=true`. [Live application screenshot](evidence/live-app-page-20261218.png) | [health/readiness summary](evidence/live-app-health-summary-20261218.png).

![Live Conference Papers application](evidence/live-app-page-20261218.png)

VPC: `10.76.0.0/16`; public subnet `10.76.1.0/24`; private subnet `10.76.2.0/24`. Terraform source is in `terraform/`. The k3s server was `10.76.1.172`; the agent was `10.76.2.86` and had no public IPv4. PostgreSQL inbound port 5432 was restricted to the VPC CIDR. Evidence: `evidence/aws-vpc-overview.png`, `evidence/aws-vpc-subnets.png`, `evidence/aws-private-subnet.png`, `evidence/aws-ec2-k3s-nodes.png`, and `evidence/aws-database-security-group.png`.

SSM verified an assumed-role identity for `dv-akim-shakirov-0873-node-role`; `aws configure list` reported credential source `iam-role` in `eu-central-1`. This confirms active CLI credentials come from the EC2 instance role. It does not prove there are no static keys on disk. [Instance-role identity evidence](evidence/ssm-instance-role-identity.png).

[VPC and subnet overview](evidence/aws-vpc-subnets.png)

[EC2 nodes and addresses](evidence/aws-ec2-k3s-nodes.png)

Live AWS review on 18 December confirmed web and nodes security groups allow all-protocol egress to `0.0.0.0/0`; the database group limits egress to `10.76.0.0/16`. Broad web/nodes egress remains configured and least-privilege egress has not been established. [Live egress inventory](evidence/security-group-egress-review-20261218.json) · [web egress screenshot](evidence/aws-web-security-group-outbound.png) · [node egress screenshot](evidence/aws-security-group-egress-nat.png) · [database egress screenshot](evidence/aws-security-group-egress-database.png). The external TCP test to PostgreSQL returned `TcpTestSucceeded: False` on 14 December 2026. The SSM instance-role check proves the active CLI identity uses an EC2 role; it does not prove the disk has no static keys. [Instance-role identity](evidence/ssm-instance-role-identity.png).

## 5. Docker and registry

The [`Dockerfile`](Dockerfile) is multi-stage and runs as non-root. ECR contains SHA-tagged images; a rolling update completed successfully. [Registry tag](evidence/ecr-app-image-tag.png). Live runtime evidence shows `uid=10001(app)` and a 131,880,321-byte image: [non-root runtime](evidence/ssm-app-container-nonroot-and-instance-role.png) · [image size](evidence/ssm-current-ecr-image-size.png). Compose is available in `compose.yaml`; a successful local run/readiness capture is still needed.

Live runtime check on 14 December 2026: `id` inside the app container returned `uid=10001(app) gid=10001(app)`. ECR reports current image tag `c17f9c49c347` at 131,880,321 bytes (~125.7 MiB).

## 6. Orchestration

Cluster: k3s on two AWS EC2 nodes. Live SSM verification on 14 December 2026 showed both nodes `Ready`; application Deployment `2/2`; app pods `Running` with 0 restarts; PostgreSQL pod `Running`; PVC `Bound` at 10 GiB; HPA `4%/60%`, 2 replicas; Prometheus and Grafana deployments available; Fluent Bit DaemonSet pods running on both nodes. Manifests are in [`k8s/`](k8s/). [Kubernetes resource inventory](evidence/kubernetes-live-resource-inventory.png). The application has probes, resource limits, Service, Ingress, HPA, ConfigMaps/Secrets and PostgreSQL StatefulSet/PVC.

HPA evidence: under load CPU reached `396%/60%`, scaling from 2 to 6 app replicas; after removing the load pod CPU fell to `3%` and HPA returned to 2 replicas. Pods remained Running without restarts. Evidence: `evidence/kubernetes-hpa-load-test-start.png`, `evidence/kubernetes-hpa-scaled-replicas.png`, `evidence/kubernetes-hpa-load-test-status.png`, `evidence/kubernetes-hpa-scale-up-details.png`, `evidence/kubernetes-hpa-load-test-pods.png`, and `evidence/kubernetes-hpa-scale-down.png`.

[HPA scale-up under load](evidence/kubernetes-hpa-scaled-replicas.png)

[HPA returned to baseline](evidence/kubernetes-hpa-scale-down.png)

Live Deployment baseline via SSM on 14 December 2026: revision 4, 2 desired/updated/available replicas, 0 unavailable, RollingUpdate strategy (`25% max unavailable`, `25% max surge`), readiness `/readyz`, liveness `/healthz`, current image `c17f9c49c347`. ReplicaSet history contains previous image `ec497aefe3df`. A controlled rollout to `ec497aefe3df` completed with 2/2 pods on separate nodes; repeated post-stabilization `/healthz` and `/readyz` checks returned HTTP 200. The first immediate `/healthz` probe returned HTTP 502 during endpoint propagation, so zero-error rollout is not claimed. `kubectl rollout undo` then restored `c17f9c49c347`; the undo completed, Deployment returned to 2/2, and repeated health/readiness checks returned HTTP 200 after one immediate transition-time 502. Rollback output included a warning that the Deployment had previously been managed with `kubectl apply` and its last-applied annotation was not updated; reconcile the live Deployment with the source manifest before the next apply. Save both SSM command outputs as evidence screenshots.

**Node cordon/eviction drill (18 December):** the public server node was cordoned, its app pod evicted, and a replacement scheduled on the agent; deployment returned to 2/2, external health stayed HTTP 200, and `/readyz` remained true. Both nodes were uncordoned afterward and final replicas were split across them. The EC2 host was not stopped and PostgreSQL remained running, so this proves app-pod rescheduling under cordon, not full host-loss recovery. [Drill summary](evidence/node-cordon-reschedule-20261218.png) | [SSM command output](evidence/node-cordon-reschedule-20261218.json) | [final state](evidence/node-cordon-final-state-20261218.json). A brief controlled 5xx drill also produced 20/20 HTTP 500 responses on the app pod while the empty `papers` table was temporarily renamed. The table was restored, row count remained 0 and readiness returned healthy. The pod counter recorded 20 errors; the `ConferencePapersHigh5xxRate` alert did not fire because the burst was shorter than its 5-minute `for` interval. [5xx drill summary](evidence/5xx-drill-summary-20261218.png) | [HTTP response capture](evidence/5xx-drill-output-20261218.json) | [metric and cleanup check](evidence/5xx-drill-metric-and-restore-20261218.json).

![Server node cordon and app-pod rescheduling](evidence/node-cordon-reschedule-20261218.png)

![Controlled 5xx burst and cleanup](evidence/5xx-drill-summary-20261218.png)

![Final live health, readiness and API checks](evidence/final-post-drill-health-20261218.png)

**Rollout/rollback:** both reached 2/2 replicas and post-stabilization health/readiness returned HTTP 200, but transition-time HTTP 502 responses occurred; zero-error rollout is not demonstrated. [Rollout](evidence/ssm-old-image-rollout-complete.png) · [Rollback](evidence/ssm-rollback-complete-and-warning.png) · [Rollback health check](evidence/ssm-rollback-command-and-health-check.png).

## 7. Database, roles, policy and backups

Engine: self-hosted PostgreSQL 16 on the private k3s agent node. S3 backup bucket has a 30-day lifecycle; a manual backup object was uploaded. Password policy is configured for minimum length 16 and no required symbol. Live API check on 18 December 2026 returned `ok=false` for a weak test input and `ok=true` for a valid test input; values are omitted from the evidence. [API output](evidence/password-policy-api-20261218.txt).

![Live password-policy API results](evidence/password-policy-check-20261218.png)

The isolated restore completed from the fresh PG16 backup; [restore evidence](evidence/restore-success-20261218.png).

The production migration is now applied. The live audit on 18 December found `admin` owns all public tables and `papers_id_seq`; `app_rw` has SELECT/INSERT/UPDATE/DELETE but no schema `CREATE` and owns no public tables; `app_ro` has SELECT but not INSERT. The repository audit passed all 12 checks. A transactional `DROP TABLE public.papers` attempt as `app_rw` was denied. [Exact audit command output](evidence/postgres-role-audit-source-20261218.txt) · [role/privilege inventory and DROP-denial output](evidence/live-postgres-privilege-audit-20261218.txt) · [visual evidence](evidence/live-postgres-privilege-audit-20261218.png).

The fresh pre-migration PG16 backup was restored to a separate empty database; `papers=0`, `restore_probe=1`, and live app readiness remained healthy. The temporary test database was removed after capturing results. [Restore verification output](evidence/restore-role-validation-20261218.txt) · [visual evidence](evidence/restore-role-validation-20261218.png) · [cleanup confirmation](evidence/restore-role-validation-cleanup-20261218.txt).

The password-policy endpoint is verified live; PostgreSQL server-side password-length enforcement is not configured. The previously failing dump and restore remain in evidence as historical attempts; current success uses a version-matched PG16 backup. AWS secret metadata and backup/lifecycle evidence are `evidence/aws-secrets-manager-secret-metadata.png`, `evidence/aws-s3-backup-objects.png`, `evidence/aws-s3-backup-objects-details.png`, `evidence/aws-s3-lifecycle-policy.png`, and `evidence/aws-s3-lifecycle-expiration.png`. SSM role and partial-restore captures are `evidence/ssm-postgres-roles-list.png`, `evidence/ssm-postgres-table-ownership-and-restore-probe.png`, and `evidence/ssm-restore-test-partial-version-mismatch.png`.

## 8. Secret management

Secrets are stored in AWS Secrets Manager and delivered to Kubernetes via SSM using the EC2 instance role. On 18 December, I manually rotated `SECRET_KEY`, synchronized the Kubernetes Secret, restarted the app Deployment and verified a 2/2 rollout and healthy readiness. [Manual rotation screenshot](evidence/secret-rotation-result-20261218.png) · [SSM output](evidence/secret-rotation-sync-20261218.txt) · [version metadata](evidence/secret-rotation-versions-20261218.json). Release `v1.3.0` includes a weekly GitHub Actions rotation workflow using OIDC and the `maintenance` environment. A manual workflow dispatch exposed a Bash/jq interpolation error before any SSM command was sent; no secret value changed. The fix is in PR #18 and passed CI. [Failed manual-run screenshot](evidence/github-actions-secret-rotation-failure-20261218.png) · [workflow run](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/actions/runs/50201204812). After PR merge, rerun manually and capture success; the first scheduled run is also pending.

![Manual SECRET_KEY rotation and successful app health check](evidence/secret-rotation-result-20261218.png)

## 9. Security checks (CI gates)

| Gate | Evidence/status |
|---|---|
| gitleaks | CI security job passed on PR #8; no leaks detected |
| Trivy image scan | CI container job passed on PR #8 |
| pip-audit | `.github/workflows/ci.yml` runs `pip-audit -r requirements.txt`; a nonzero result fails the job |
| IaC scan | CI `iac` job passed on PR #8 |
| Password policy | `.github/workflows/ci.yml` checks weak-password rejection and strong-password acceptance; assertion failure fails the job |
| Blocked PR and fix | PR #7 IaC scan blocked HIGH KSV-0118; corrected configuration passed all four checks on PR #8 |

Source workflow `.github/workflows/ci.yml` configures Gitleaks, pip-audit, Trivy image HIGH/CRITICAL, and Terraform/Kubernetes IaC HIGH/CRITICAL scans as blocking steps (`exit-code: 1` for Trivy). It also checks weak-password rejection and strong-password acceptance. PR #7 was blocked when the IaC scan found HIGH KSV-0118 default pod security contexts; PR #8 corrected the manifests and all required checks passed. [Blocked PR #7 screenshot](evidence/github-actions-blocked-iac-pr7.png) · [Passing PR #8 screenshot](evidence/github-actions-fixed-pr8.png) · [summary](evidence/security-gate-blocked-and-fixed-20261218.txt).

## 10. Monitoring

Live SSM verification on 14 December 2026 returned `/healthz` HTTP 200 and `/readyz` `ready=true`, `db=true`, `storage=true`. Prometheus API showed both `conference-papers` and `postgres-exporter` targets `up` with empty `lastError`; all four alert rules loaded with health `ok`. A controlled drill temporarily pointed only postgres-exporter to `127.0.0.1:1`; the existing `PostgreSQLDown` alert entered `firing` after its 2-minute `for` interval. The exporter was restored automatically; the alert cleared, both targets returned `up`, and application readiness remained true. Evidence: `evidence/prometheus-postgresdown-drill.txt` and `evidence/grafana-postgresdown-drill.png`. Grafana 11.5.2 returned `database: ok`; dashboard JSON is in `monitoring/grafana-dashboard.json`.

[Grafana dashboard evidence](evidence/grafana-dashboard-security-summary.png)

[Prometheus target and rules evidence](evidence/prometheus-targets-and-rules-cli.png)

**Completed drills:** PostgreSQLDown firing/recovery; app-pod rescheduling while the server node was cordoned; and a short 5xx burst that produced 20 HTTP 500s. The host was not stopped, and the configured 5-minute 5xx alert did not reach firing. A full EC2 host-loss drill and 5xx alert firing/recovery remain outstanding. Dashboard panels show request rate and p95 latency, paper count, database health, and exporter health. [Dashboard](evidence/grafana-dashboard-normal-metrics.png) · [Prometheus targets/rules](evidence/prometheus-targets-and-rules-cli.png) · [Alert output](evidence/prometheus-postgresdown-drill.txt) · [Alert screenshot](evidence/grafana-postgresdown-drill.png).

## 11. Logging

Fluent Bit sends logs to CloudWatch Logs group `/aws/k3s/dv-akim-shakirov-0873`. A live AWS CLI check on 18 December confirmed 30-day retention; Logs Insights matched the request ID `evidence-fixed-20261214-01` to a `/readyz` request returning 200. [Retention metadata](evidence/cloudwatch-log-group-retention-20261218.json) · [query and result](evidence/cloudwatch-request-id-query-20261218.json) · [Logs Insights screenshot](evidence/cloudwatch-logs-insights-request-id.png).

[CloudWatch Logs Insights request ID query](evidence/cloudwatch-logs-insights-request-id.png)

## 12. CI/CD

PR CI is implemented in `.github/workflows/ci.yml`. The deploy/release workflow uses GitHub-hosted runners, GitHub OIDC, ECR and SSM. Release `v1.3.0` passed the production deployment and GitHub Release jobs. A manual rotation dispatch on 18 December exposed an unescaped jq variable in the workflow and failed before sending a command to EC2; no secret update was made. The escaping fix is in [PR #18](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/18); its test, security, container and IaC checks all passed. [PR #18 checks screenshot](evidence/github-actions-pr18-checks.png). After merge, rerun the manual workflow and capture its result. The first cron-triggered run is separately pending the next scheduled execution.

[Successful v1.3.0 deployment and release workflow](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/actions/runs/50199303231)

## 13. Infrastructure as code

Terraform is in `terraform/` and covers network, VMs, cluster, registry, buckets, firewall and secret placeholders. A binary plan was saved locally as [`terraform/tfplan-final`](terraform/tfplan-final) on 18 December; it reports `5 to add, 1 to change, 5 to destroy`. It replaces the running k3s server, agent and NAT instance, EIP association and monitoring provisioner, so it was not applied. This is not a clean no-op plan; the binary is git-ignored and should not be submitted. No teardown or from-zero redeployment was performed. [Sanitized plan summary](evidence/terraform-plan-summary-20261218.txt).

![Terraform plan summary; not applied](evidence/terraform-plan-summary-20261218.png)

## 14. Decisions (ADRs)

| ADR | Decision | Alternatives considered | Reason |
|---|---|---|---|
| [0001](docs/adr/0001-k3s.md) | k3s on two EC2 nodes | managed Kubernetes | fit the variant and resource constraints |
| [0002](docs/adr/0002-fluent-bit-cloudwatch.md) | Fluent Bit to CloudWatch | other log agents/stacks | AWS-native centralized logs |
| [0003](docs/adr/0003-secrets.md) | Secrets Manager with SSM delivery | plaintext/config-only secrets | keep secret values out of Git and use instance role |
| [0004](docs/adr/0004-backups.md) | scheduled PostgreSQL dumps to S3 | snapshots only | portable logical backup and retention |

## 15. Cost and teardown

[`docs/cost.md`](docs/cost.md) estimates the current live stack at $62.14/month baseline list price: three `t3.small` instances, three 8 GiB gp3 volumes and two public IPv4 addresses. It excludes usage-based services, data transfer, CPU-credit surplus, and taxes. A fresh read-only Terraform plan on 18 December still proposes 5 additions, 1 in-place change, and 5 destroys, including replacements of both k3s nodes and NAT; it was not applied because replacing the agent can remove PostgreSQL local-path data. [Plan summary](evidence/terraform-plan-review-20261218.txt). No teardown or from-zero redeployment was performed; do not run destroy against this active stack without a deliberate decommission decision.

## 16. Reflection

The hardest issue was tracing application logs into CloudWatch: Kubernetes metadata filtering removed the original log field while the Fluent Bit output still expected it. Removing the incompatible `log_key` setting, restarting the DaemonSet and finding a test `request_id` in Logs Insights verified the fix. The live PostgreSQL owner migration, isolated PG16 restore, and protected `v1.3.0` release are now verified. Remaining work includes merging and validating the rotation fix, capturing its first scheduled run, PostgreSQL-side password-length enforcement, a full host-loss drill, 5xx alert firing/recovery, and a deliberate teardown or fresh deployment.

## Final checklist before submission

- [x] Merge the release changes through protected `main`, run the `v1.3.0` tag deployment, and publish the GitHub Release. [Workflow](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/actions/runs/50199303231) · [Release](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.3.0).
- [x] Verify current live application `/healthz`, `/readyz`, and `/api/papers` HTTP 200. [Output](evidence/live-health-20261218.txt).
- [x] Restore a fresh PG16 backup to `restore_validation_20261218`; verify `papers=0` and `restore_probe=1` and confirm app readiness. [Evidence](evidence/restore-success-20261218.png).
- [x] Verify live DB metadata: app_ro cannot INSERT on papers; evidence also shows app_rw still owns the table and admin is absent. [Audit](evidence/live-postgres-privilege-check-20261218.png). Weak/valid password API results are [captured](evidence/password-policy-check-20261218.png).
- [x] Verify live ownership/grants and prove app_rw cannot DROP. [Audit](evidence/postgres-role-audit-source-20261218.txt) · [DROP denial](evidence/live-postgres-privilege-audit-20261218.txt).
- [ ] Configure PostgreSQL-side password-length policy; application endpoint checks are captured above, but database-side enforcement is not configured.
- [x] Manually rotate `SECRET_KEY`, sync the Kubernetes Secret, verify 2/2 rollout and `/healthz`/`/readyz` 200. [Evidence](evidence/secret-rotation-result-20261218.png).
- [ ] Merge PR #18, rerun manual secret rotation successfully, then capture the first weekly scheduled run. The current manual attempt failed before SSM was invoked; no production secret was changed.
- [x] Cordon/eviction rescheduling drill captured; the host was not stopped. [Evidence](evidence/node-cordon-reschedule-20261218.png).
- [x] Run a brief controlled 5xx drill (20 HTTP 500s) and restore the table; the alert did not fire because the burst was shorter than its 5-minute interval. [Evidence](evidence/5xx-drill-summary-20261218.png).
- [ ] Capture 5xx alert firing/recovery after the full `for` interval and simulate full EC2 host loss/recovery. The cordon/eviction drill and brief 5xx burst are complete; see the evidence above.
- [x] Capture a security gate blocking a PR and the corrected PR passing. [PR #7 blocked](evidence/github-actions-blocked-iac-pr7.png) · [PR #8 fixed](evidence/github-actions-fixed-pr8.png).
- [x] Review broad security-group egress and collect a current full-history gitleaks result. Broad web/nodes egress remains; see the live inventory and scan evidence above.
- [x] Capture a current list-price estimate and review a fresh Terraform plan. Do not apply the instance replacements; teardown or redeployment from zero remains outstanding. [Estimate](docs/cost.md) · [plan summary](evidence/terraform-plan-review-20261218.txt).
- [ ] Export the report to PDF and submit `evidence/` alongside it; the evidence folder is git-ignored. The binary Terraform plan is local-only and should not be submitted.
- [ ] Keep credentials, secret values, kubeconfig, Terraform state, and private keys out of the submission.
