# CSS4003 DevOps 2 вЂ” Final Project Report

**Student:** Akim Shakirov  
**Repository:** [EQZD/dv-akim-shakirov-0873-campus-platform](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform)  
**Final commit:** pending final submission tag (current `main`: `cc56e56`, verify before submission)  
**Cloud track:** AWS Learner Lab  
**Demo video:** not recorded yet  
**Live URL:** previously available; verify before presentation.

> Evidence status: this report distinguishes recorded checks from gaps. Screenshots and command output are in `evidence/`; screenshots must also be included in the submitted PDF because the folder is git-ignored. Recheck live-state statements and capture missing evidence before submission.

## 0. My variant

| Field | My value | Where applied |
|---|---|---|
| theme | Conference papers | `app/`, `terraform/`, `k8s/` |
| resource_prefix | `dv-akim-shakirov-0873` | Terraform and AWS resource names |
| vpc_cidr | `10.76.0.0/16` | Terraform VPC; evidence `evidence/aws-vpc-overview.png`, `evidence/aws-vpc-subnets.png` |
| db_engine | PostgreSQL 16, self-hosted | Kubernetes StatefulSet |
| clickhouse_required | no | Variant file `PERSONALVARIANT.txt` |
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

Evidence: S3 listing on 14 December 2026 showed four backup objects, including `20261214T043500Z.sql.gz`. The Kubernetes CronJob `dv-akim-shakirov-0873-postgres-backup` was scheduled at `35 4 * * *`; recorded scheduled and manual Jobs completed. A restore attempt exposed a version mismatch (`pg_dump` 17.12 against PostgreSQL 16.6) and was partial; it is not successful restore evidence. PR #9 fixed the backup client major-version check and was merged with CI passing. PR #12 adds safeguards requiring an explicit non-production, empty restore target; it is open and all four CI jobs passed as of 18 December 2026. A clean restore has not been completed. The AWS CLI session expired before a new cloud verification could run. Refresh Learner Lab credentials, verify a new backup, restore to an empty test database, prove restored data, and save command output before claiming this criterion complete.

## 3. Git workflow

**Branch protection:** screenshot `evidence/github-branch-protection-main.png` shows a rule matching `main`, requiring pull requests, one approval, and status checks before merging. The required-check names are shown separately on PR #8вЂ™s Checks tab.  
**PRs:** PRs [#8](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/8), [#9](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/9), [#10](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/10), and [#11](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/11) are merged. PRs [#12](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/12), [#13](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/13), and [#14](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/14) are open. The rubric requires at least 8 merged PRs over time; current count is 4.  
**Releases:** one GitHub release exists, `v1.0.0 — Conference Papers Platform`. The rubric requires at least 3 semantic-version Releases and a `CHANGELOG.md`. A v1.1.0 changelog entry is included in open PR #12; it is not yet merged or released. Two further releases remain after v1.0.0.  
**Conventional commits:** project commits use conventional prefixes.  
**gitleaks:** CI scans full history on PRs; latest passing runs are linked from PRs #10–#12. A separate final full-history scan and evidence capture are still needed.
**Pending follow-up:** PR #12 (`fix/guard-postgres-restore-target`) adds an explicit empty test target guard and changelog entry. It is open; merge it before creating the v1.1.0 GitHub release.

PR #8 checks passed before merge: `test`, `security`, `container`, and `iac` (4/4 successful). The security summary reported вЂњNo leaks detectedвЂќ. Branch protection screenshot shows the `main` rule requires pull requests, one approval, and status checks. The screenshots below are embedded in this report.

**Branch protection for `main`:**

![GitHub branch protection rule for main](evidence/github-branch-protection-main.png)

**PR #8 merged after review:**

![Merged PR #8 with approving reviewer](evidence/github-pr8-merged-review.png)

**All four required CI jobs passed:**

![PR #8 checks: test, security, container, and iac](evidence/github-pr8-checks-merged.png)

**Actions run and security summary:**

![GitHub Actions CI summary](evidence/github-pr8-actions.png)

**Repository PR list and release count:**

![Pull request list](evidence/github-pull-requests.png)

![Repository overview showing one release](evidence/github-repository-release.png)

## 4. Cloud and network

VPC: `10.76.0.0/16`; public subnet `10.76.1.0/24`; private subnet `10.76.2.0/24`. Terraform source is in `terraform/`. The k3s server was `10.76.1.172`; the agent was `10.76.2.86` and had no public IPv4. PostgreSQL inbound port 5432 was restricted to the VPC CIDR. Evidence: `evidence/aws-vpc-overview.png`, `evidence/aws-vpc-subnets.png`, `evidence/aws-private-subnet.png`, `evidence/aws-ec2-k3s-nodes.png`, and `evidence/aws-database-security-group.png`.

SSM command on the server returned `arn:aws:sts::804297435531:assumed-role/dv-akim-shakirov-0873-node-role/i-02cc9dcc1112dfc74`, and `aws configure list` reported credential source `iam-role` and region `eu-central-1`. This confirms the active CLI credentials come from the EC2 instance role. It does not by itself prove that no static keys exist on disk.

![VPC and subnet overview](evidence/aws-vpc-subnets.png)

![EC2 nodes and addresses](evidence/aws-ec2-k3s-nodes.png)

The screenshots show broad outbound rules (`0.0.0.0/0`) on some security groups. Least-privilege egress is not established and should be reviewed. External TCP test from the user's Internet-connected PC (`192.168.1.171`) to the public server IP `3.79.148.77:5432` returned `TcpTestSucceeded: False` and `PingSucceeded: False` on 14 December 2026. Include this command output or a screenshot as proof that PostgreSQL is unreachable from the Internet. No long-lived keys on VMs should be evidenced with an instance-role/identity check.

## 5. Docker and registry

The [`Dockerfile`](Dockerfile) is multi-stage and runs the service as a non-root user. ECR contains image tag `30a42ca4e3ff`; a rolling update completed successfully. Evidence: `evidence/ecr-app-image-tag.png`. Live runtime evidence shows the app runs as `uid=10001(app)` and the current ECR image size is 131,880,321 bytes: `evidence/ssm-app-container-nonroot-and-instance-role.png` and `evidence/ssm-current-ecr-image-size.png`. Compose is available in `compose.yaml`; attach a successful local run/readiness result if this criterion is being claimed.

Live runtime check on 14 December 2026: `id` inside the app container returned `uid=10001(app) gid=10001(app)`. ECR reports current image tag `c17f9c49c347` at 131,880,321 bytes (~125.7 MiB).

## 6. Orchestration

Cluster: k3s on two AWS EC2 nodes. Live SSM verification on 14 December 2026 showed both nodes `Ready`; application Deployment `2/2`; app pods `Running` with 0 restarts; PostgreSQL pod `Running`; PVC `Bound` at 10 GiB; HPA `4%/60%`, 2 replicas; Prometheus and Grafana deployments available; Fluent Bit DaemonSet pods running on both nodes. Manifests are in `k8s/`. The application has probes, resource limits, Service, Ingress, HPA, ConfigMaps/Secrets and PostgreSQL StatefulSet/PVC. The command output was supplied in chat; save a terminal/SSM screenshot to `evidence/` for the final PDF.

HPA evidence: under load CPU reached `396%/60%`, scaling from 2 to 6 app replicas; after removing the load pod CPU fell to `3%` and HPA returned to 2 replicas. Pods remained Running without restarts. Evidence: `evidence/kubernetes-hpa-load-test-start.png`, `evidence/kubernetes-hpa-scaled-replicas.png`, `evidence/kubernetes-hpa-load-test-status.png`, `evidence/kubernetes-hpa-scale-up-details.png`, `evidence/kubernetes-hpa-load-test-pods.png`, and `evidence/kubernetes-hpa-scale-down.png`.

![HPA scale-up under load](evidence/kubernetes-hpa-scaled-replicas.png)

![HPA returned to baseline](evidence/kubernetes-hpa-scale-down.png)

Live Deployment baseline via SSM on 14 December 2026: revision 4, 2 desired/updated/available replicas, 0 unavailable, RollingUpdate strategy (`25% max unavailable`, `25% max surge`), readiness `/readyz`, liveness `/healthz`, current image `c17f9c49c347`. ReplicaSet history contains previous image `ec497aefe3df`. A controlled rollout to `ec497aefe3df` completed with 2/2 pods on separate nodes; repeated post-stabilization `/healthz` and `/readyz` checks returned HTTP 200. The first immediate `/healthz` probe returned HTTP 502 during endpoint propagation, so zero-error rollout is not claimed. `kubectl rollout undo` then restored `c17f9c49c347`; the undo completed, Deployment returned to 2/2, and repeated health/readiness checks returned HTTP 200 after one immediate transition-time 502. Rollback output included a warning that the Deployment had previously been managed with `kubectl apply` and its last-applied annotation was not updated; reconcile the live Deployment with the source manifest before the next apply. Save both SSM command outputs as evidence screenshots.

**Failure and rollout drills:** the node failure drill and 5xx/error-rate drill were run and reviewed in Grafana during the live project work. The current evidence folder contains the HPA drill and an exporter-down alert drill, but does not contain a clearly labeled capture of the node failure or 5xx drill, so those results need their original screenshots added before they can be cited here. The controlled rolling update and rollback evidence is in `evidence/ssm-old-image-rollout-complete.png`, `evidence/ssm-rollback-complete-and-warning.png`, and the associated progress/health snapshots. Both operations reached 2/2 replicas and repeated post-stabilization health/readiness checks returned HTTP 200; transition-time requests briefly returned 502, so zero-error behavior is not claimed.

## 7. Database, roles, policy and backups

Engine: self-hosted PostgreSQL 16 on the private k3s agent node. S3 backup bucket has a 30-day lifecycle; a manual backup object was uploaded. Password policy is configured for minimum length 16 and no required symbol. Live API check on 14 December 2026 rejected the test value `short` (`ok=false`) and accepted `StrongPassword2026` (`ok=true`); neither value is a real credential. Capture the SSM output as evidence.

Live PostgreSQL role inspection on 14 December 2026 found `app_ro` and `app_rw`; the `admin` role was absent. The tables `papers` and `restore_probe` are owned by `app_rw`; metadata check showed `app_ro` has no INSERT privilege on either (`ro_insert=false`). Because `app_rw` owns these tables, it can drop them and full least-privilege separation was not demonstrated. PR #10 is merged: Kubernetes now disables app-driven schema creation and the SQL role example grants DML to `app_rw`. PR #11 is merged and adds [migration instructions](docs/postgres-role-migration.md) plus a read-only [privilege audit](ops/check-postgres-privileges.sql). These changes have not been applied to the live database.

**Still needed:** after a verified fresh restore, provision/use `admin`, transfer reviewed object ownership, then run the audit and prove `app_rw` cannot DROP and `app_ro` cannot INSERT; show the database password policy rejects a weak password; complete a clean isolated restore. The API-level weak/strong password check is recorded. AWS secret metadata and backup/lifecycle evidence are `evidence/aws-secrets-manager-secret-metadata.png`, `evidence/aws-s3-backup-objects.png`, `evidence/aws-s3-backup-objects-details.png`, `evidence/aws-s3-lifecycle-policy.png`, and `evidence/aws-s3-lifecycle-expiration.png`. SSM role and partial-restore captures are `evidence/ssm-postgres-roles-list.png`, `evidence/ssm-postgres-table-ownership-and-restore-probe.png`, and `evidence/ssm-restore-test-partial-version-mismatch.png`.

## 8. Secret management

Secrets are stored in AWS Secrets Manager and were initially delivered to Kubernetes via SSM Run Command using the instance role. Persistent ESO or equivalent synchronization has not been confirmed. Secret rotation and proof that the app remains healthy afterward are not yet demonstrated. Never include secret values in screenshots.

## 9. Security checks (CI gates)

| Gate | Evidence/status |
|---|---|
| gitleaks | CI security job passed on PR #8; no leaks detected |
| Trivy image scan | CI container job passed on PR #8 |
| pip-audit | `.github/workflows/ci.yml` runs `pip-audit -r requirements.txt`; a nonzero result fails the job |
| IaC scan | CI `iac` job passed on PR #8 |
| Password policy | `.github/workflows/ci.yml` checks weak-password rejection and strong-password acceptance; assertion failure fails the job |
| Blocked PR and fix | not yet evidenced |

The PR #8 Actions screenshot is `evidence/github-pr8-actions.png`. Source workflow `.github/workflows/ci.yml` configures Gitleaks, pip-audit, Trivy image HIGH/CRITICAL, and Terraform/Kubernetes IaC HIGH/CRITICAL scans as blocking steps (`exit-code: 1` for Trivy). It also checks weak-password rejection and strong-password acceptance. The CI screenshot shows successful jobs, but a gate-blocked PR and its subsequent fix still need evidence.

## 10. Monitoring

Live SSM verification on 14 December 2026 returned `/healthz` HTTP 200 and `/readyz` `ready=true`, `db=true`, `storage=true`. Prometheus API showed both `conference-papers` and `postgres-exporter` targets `up` with empty `lastError`; all four alert rules loaded with health `ok`. A controlled drill temporarily pointed only postgres-exporter to `127.0.0.1:1`; the existing `PostgreSQLDown` alert entered `firing` after its 2-minute `for` interval. The exporter was restored automatically; the alert cleared, both targets returned `up`, and application readiness remained true. Evidence: `evidence/prometheus-postgresdown-drill.txt` and `evidence/grafana-postgresdown-drill.png`. Grafana 11.5.2 returned `database: ok`; dashboard JSON is in `monitoring/grafana-dashboard.json`.

![Grafana dashboard evidence](evidence/grafana-dashboard-security-summary.png)

![Prometheus target and rules evidence](evidence/prometheus-targets-and-rules-cli.png)

**Completed drills:** PostgreSQLDown firing and recovery, node failure, and the 5xx/error-rate drill were performed. The former has a saved Grafana screenshot and Prometheus output; the node failure and 5xx captures should be copied into `evidence/` from the original screenshots to make those two drills independently verifiable in the report. Dashboard panels show request rate and p95 latency (RED), paper count, database health and PostgreSQL exporter health. Evidence: `evidence/grafana-dashboard-normal-metrics.png`, `evidence/prometheus-targets-and-rules-cli.png`, `evidence/grafana-dashboard-postgres-exporter-down.png`, `evidence/grafana-dashboard-postgres-exporter-recovered.png`, `evidence/grafana-postgresdown-drill.png`, and `evidence/prometheus-postgresdown-drill.txt`.

## 11. Logging

Fluent Bit sends logs to CloudWatch Logs group `/aws/k3s/dv-akim-shakirov-0873`, configured for 30-day retention. After fixing the Fluent Bit `log_key` configuration, Logs Insights found one request by `request_id` `evidence-fixed-20261214-01`. Evidence: `evidence/cloudwatch-logs-insights-request-id.png`. Add a log-group retention screenshot and the actual query/result if not already included in the submitted evidence.

![CloudWatch Logs Insights request ID query](evidence/cloudwatch-logs-insights-request-id.png)

## 12. CI/CD

PR CI is implemented in `.github/workflows/ci.yml`; recent PRs #10–#14 have passing checks. PR #14 proposes `.github/workflows/deploy-release.yml` using a self-hosted runner and EC2 instance role because Learner Lab cannot create the GitHub OIDC role. The runner and protected `production` Environment still need configuration; neither main deployment nor approved tag release has been demonstrated. Show successful deploy and rollback before claiming CI/CD complete.

## 13. Infrastructure as code

Terraform is in `terraform/` and covers network, VMs, cluster, registry, buckets, firewall and secret placeholders. Recorded checks: `terraform fmt -check` passed; `terraform validate` succeeded with a deprecated `managed_policy_arns` warning. A clean plan after apply and destroy/apply-from-zero proof are not available. Terraform state is not committed. `docs/teardown.md` contains the command but no real destroy output; AWS resources may still be running and incurring cost.

## 14. Decisions (ADRs)

| ADR | Decision | Alternatives considered | Reason |
|---|---|---|---|
| [0001](docs/adr/0001-k3s.md) | k3s on two EC2 nodes | managed Kubernetes | fit the variant and resource constraints |
| [0002](docs/adr/0002-fluent-bit-cloudwatch.md) | Fluent Bit to CloudWatch | other log agents/stacks | AWS-native centralized logs |
| [0003](docs/adr/0003-secrets.md) | Secrets Manager with SSM delivery | plaintext/config-only secrets | keep secret values out of Git and use instance role |
| [0004](docs/adr/0004-backups.md) | scheduled PostgreSQL dumps to S3 | snapshots only | portable logical backup and retention |

## 15. Cost and teardown

Estimate: `docs/cost.md` describes two `t3.small` nodes, one `t3.nano` NAT instance, EBS, S3 and CloudWatch; verify current prices with AWS Pricing Calculator and include a link before submission. Teardown: no `terraform destroy` has been run, so there is no teardown proof. Capture and append destroy output only after saving evidence and deciding to decommission the environment.

## 16. Reflection

The hardest issue was tracing application logs into CloudWatch: Kubernetes metadata filtering removed the original log field while the Fluent Bit output still expected it. Removing the incompatible `log_key` setting, restarting the DaemonSet and finding a test `request_id` in Logs Insights verified the fix. With more time, I would complete failure/restore drills, automate secret rotation and deployment, tighten egress, and collect repeatable evidence for every rubric criterion.

## Final checklist before submission

- [ ] Export this report to PDF and attach all evidence images.
- [ ] Verify branch protection, reach 8 merged PRs over project time (4 currently merged), and publish 3 semantic releases (1 currently exists); do not create artificial history solely to inflate counts.
- [ ] Capture a gate-blocked PR and its fix; rerun gitleaks over full history.
- [ ] Finish node failure evidence, clean restore, database role/password-policy proof, secret rotation, CI/CD deploy/approval/rollback, and Terraform teardown evidence where feasible.
- [ ] Complete firewall least-privilege review, final cost estimate, and short demo video.
- [ ] Do not publish credentials, secret values, kubeconfig, Terraform state, or private keys.

