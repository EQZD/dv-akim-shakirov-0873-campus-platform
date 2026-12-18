# Evidence screenshots

Use the relative links below to open the image or output. Evidence is committed with the project; keep credentials, private keys, kubeconfig, and secret values out of it. Historical screenshots are linked from `REPORT.md`.

## Current release
- [GitHub Release v1.3.0](github-release-v1-3-0.png)
- [Successful v1.3.0 deployment and release workflow](github-actions-deploy-v1-3-0.png)
- [GitHub Release v1.1.0](github-release-v1-1-0-page.png)
- [Successful v1.1.0 deployment workflow](github-actions-deploy-v1-1-0.png)
- [Previous release v1.0.0](github-release-v1-0-0-page.png)

## AWS and network
- [VPC overview](aws-vpc-overview.png)
- [VPC subnets](aws-vpc-subnets.png)
- [Private subnet](aws-private-subnet.png)
- [EC2 k3s nodes](aws-ec2-k3s-nodes.png)
- [Database security group](aws-database-security-group.png)
- [Instance role identity](ssm-instance-role-identity.png)
- [Secrets Manager metadata; no secret value](aws-secrets-manager-secret-metadata.png)
- [S3 backup objects](aws-s3-backup-objects.png)
- [S3 lifecycle policy](aws-s3-lifecycle-policy.png)

## Application, Kubernetes, monitoring and logs
- [Application home page](app-conference-papers-homepage.png)
- [Kubernetes resource inventory](kubernetes-live-resource-inventory.png)
- [HPA load test start](kubernetes-hpa-load-test-start.png)
- [HPA scale up](kubernetes-hpa-scaled-replicas.png)
- [HPA scale down](kubernetes-hpa-scale-down.png)
- [Grafana dashboard](grafana-dashboard-normal-metrics.png)
- [PostgreSQLDown alert drill](grafana-postgresdown-drill.png)
- [Prometheus drill output](prometheus-postgresdown-drill.txt)
- [CloudWatch request ID query](cloudwatch-logs-insights-request-id.png)
- [Partial restore attempt; not successful restore proof](ssm-restore-test-partial-version-mismatch.png)
- [Database roles](ssm-postgres-roles-list.png)
- [Table ownership and privilege evidence](ssm-postgres-table-ownership-and-restore-probe.png)
- [Deployment rollback output](ssm-rollback-complete-and-warning.png)

## GitHub workflow
- [PR #7 blocked by IaC security gate](github-actions-blocked-iac-pr7.png)
- [PR #8 with fixed configuration](github-actions-fixed-pr8.png)
- [PR #18 required checks](github-actions-pr18-checks.png)
- [Manual rotation workflow failure before SSM invocation](github-actions-secret-rotation-failure-20261218.png)
- [Branch protection](github-branch-protection-main.png)
- [PR #8 merged with review](github-pr8-merged-review.png)
- [PR #8 checks](github-pr8-checks-merged.png)
- [PR list](github-pull-requests.png)

## Evidence captured 18 December 2026
- [CloudWatch log group 30-day retention metadata](cloudwatch-log-group-retention-20261218.json) and [request-ID Logs Insights result](cloudwatch-request-id-query-20261218.json).
- [Full-history Gitleaks scan: 36 commits, no leaks](gitleaks-full-history-20261218.txt).
- [Live security-group egress review](security-group-egress-review-20261218.json).
- [Current AWS list-price estimate](aws-price-list-estimate-20261218.txt) and [Terraform plan review](terraform-plan-review-20261218.txt); the plan was not applied.
- [Live app screenshot](live-app-page-20261218.png) - direct browser capture of the public service.
- [Live health and readiness results](live-app-health-summary-20261218.png), [final post-drill health screenshot](final-post-drill-health-20261218.png) and [raw final HTTP checks](final-post-drill-health-20261218.txt).
- [Server node cordon/eviction and app-pod rescheduling](node-cordon-reschedule-20261218.png), [SSM drill output](node-cordon-reschedule-20261218.json), and [final recovered state](node-cordon-final-state-20261218.json). The EC2 host itself remained on.
- [20-request 5xx drill summary](5xx-drill-summary-20261218.png), [HTTP status output](5xx-drill-output-20261218.json), and [metric/cleanup verification](5xx-drill-metric-and-restore-20261218.json). The 5-minute alert did not reach firing.
- [Password policy API screenshot](password-policy-check-20261218.png) and [sanitized API output](password-policy-api-20261218.txt); no submitted test values are shown.
- [Live PostgreSQL role and privilege check](live-postgres-privilege-check-20261218.png) and [sanitized output](live-postgres-privilege-check-20261218.txt); app_rw still owns the table.
- [Successful isolated restore screenshot](restore-success-20261218.png); [restore SSM output](restore-test-20261218.json), [post-restore row counts](restore-row-verification-20261218.json), and [fresh PG16 backup output](backup-client16-20261218.json).
- [Restore database inventory](restore-target-inventory-20261218.json) showing prior test database state before the new isolated restore.
- [Manual SECRET_KEY rotation and app health after rollout](secret-rotation-result-20261218.png), [SSM sync/rollout output](secret-rotation-sync-20261218.txt), and [version metadata](secret-rotation-versions-20261218.json). A later manual workflow dispatch failed before SSM was invoked; its fix is in PR #18. Manual verification after merge and the first scheduled run remain pending.
- [Rotation disabled before manual update](secrets-rotation-disabled-before-20261218.png).
- [Terraform plan summary](terraform-plan-summary-20261218.png) and [sanitized counts](terraform-plan-summary-20261218.txt); the plan was not applied because it replaces running nodes.
- [Current live health/readiness/API checks](live-health-20261218.txt), captured 18 December 2026 at 00:44 UTC.
- [Exact PostgreSQL audit script output](postgres-role-audit-source-20261218.txt), [live role/grant inventory plus DROP denial](live-postgres-privilege-audit-20261218.txt), and its [visual transcript](live-postgres-privilege-audit-20261218.png).
- [Fresh isolated restore verification](restore-role-validation-20261218.txt) and [visual transcript](restore-role-validation-20261218.png); the pre-migration backup restored `papers=0`, `restore_probe=1`, and readiness stayed healthy. [Temporary database cleanup](restore-role-validation-cleanup-20261218.txt).

## Still outstanding
- Merge PR #18 through protected `main`, then rerun the fixed manual rotation workflow and capture success. The current attempt failed before sending a command to EC2.
- Capture the first cron-triggered weekly Secrets Manager rotation; the next scheduled time is 21 December 2026 at 03:17 UTC.
- Full EC2 host-loss/recovery and 5xx alert firing/recovery; the completed cordon/eviction and brief 5xx burst are documented above.
- PostgreSQL server-side password-length policy.
- Clean/no-op Terraform plan, teardown, or a fresh from-zero deployment; current plan has destructive replacements.

