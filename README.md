# Conference Papers Platform — CSS4003 DevOps 2

An individually configured DevOps project for deploying and operating a
conference-paper service on AWS. It uses Terraform, a two-node k3s cluster,
self-hosted PostgreSQL, S3 backups, Prometheus/Grafana and Fluent Bit logs in
CloudWatch. See the [architecture diagram](docs/architecture.mmd) and the
[current project report](REPORT.md) for implementation status and evidence.

## What the app does

- Stores **conference papers** (title, abstract, conference and authors) in
  self-hosted **PostgreSQL**.
- Stores **attachments** in object storage: a local folder, **Amazon S3** or
  **Google Cloud Storage**.
- Optionally records every write as an event in **ClickHouse** (analytics).
- Exposes **health checks**, **Prometheus metrics** and **JSON logs**.
- Has a **password policy checker** you can use in your security checks.

## Run it locally (5 minutes)

You need Docker with Compose.

```bash
cp .env.example .env            # edit the values; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
curl -X POST localhost:8000/api/papers -H 'content-type: application/json' -d '{"title":"Reliable Kubernetes Deployments","conference":"CSS4003"}'
```

Other local setups:

```bash
# MySQL instead of PostgreSQL: switch DB_URL in .env to the mysql line, then
docker compose --profile mysql up --build
# ClickHouse analytics: uncomment CLICKHOUSE_URL in .env, then
docker compose --profile clickhouse up --build
# Prometheus (:9090) + Grafana (:3000, admin / GRAFANA_ADMIN_PASSWORD) with a ready dashboard
docker compose --profile monitoring up --build
# Port already taken on your machine? APP_PORT=8080 GRAFANA_PORT=3300 docker compose ...
```

Run the tests and the linter without Docker:

```bash
make venv && make test && make lint
```

## Configuration (environment variables)

Every setting is an environment variable. **Any secret can instead be read from
a file**: set `NAME_FILE=/path/to/file` (this is how Kubernetes and Docker
secrets are mounted).

| Variable | Required | Example / default | Meaning |
|---|---|---|---|
| `SECRET_KEY` | **yes** | 48 random chars | App secret. The app refuses to start if it's missing or shorter than 32 characters. |
| `DB_URL` | **yes** | `postgresql+psycopg://app_rw:${DB_PASSWORD}@db:5432/campus` | Database. Use `mysql+pymysql://...` for MySQL. |
| `DB_PASSWORD` | if `DB_URL` has `${DB_PASSWORD}` | from your secret manager | Filled into `DB_URL` and URL-encoded by the app. |
| `DB_AUTO_CREATE` | no | `yes` | Creates tables at app startup for local development. Set to `no` in production and apply schema changes with the database admin role. |
| `CLICKHOUSE_URL` | no | `clickhouse://analytics:PW@clickhouse:8123/campus` | Enables the ClickHouse events table. |
| `STORAGE_BACKEND` | no | `local` · `s3` · `gcs` | Where attachments go. |
| `BUCKET` | for s3/gcs | `ivanov-230103-files` | Bucket name (or a folder for `local`). |
| `APP_NAME` | no | `Conference papers` | Shown on the home page. |
| `APP_OWNER` | no | `Ivanov Ivan (230103001)` | **Put your name and ID here.** Shown on `/` and `/info`. |
| `APP_VERSION`, `GIT_SHA` | no | set by your CI | Shown on `/info`; useful to prove which release is running. |
| `LOG_LEVEL`, `LOG_FORMAT` | no | `INFO`, `json` | Logging. Keep JSON in production. |
| `PASSWORD_MIN_LENGTH` | no | `16` | Minimum password length. |
| `PASSWORD_REQUIRE_SYMBOL` | no | `no` | Password symbol requirement for this variant. |

Cloud credentials are **not** configured here. boto3 (AWS) and
google-cloud-storage (GCP) use their default credential chains: an instance
role or service account in the cloud, `AWS_ENDPOINT_URL` for local emulators.
Never put access keys in the image, the repo or `.env` files you commit.

## Endpoints

| Method & path | What it does |
|---|---|
| `GET /` | HTML page with app name, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up (no dependencies checked) |
| `GET /readyz` | Readiness: database and storage reachable, else **503** |
| `GET /metrics` | Prometheus: request, latency, `papers_total` and `db_up` metrics |
| `GET/POST /api/papers` | List (with `limit`, `offset`) / create conference papers |
| `GET/PUT/DELETE /api/papers/{id}` | Read / update / delete one paper |
| `POST/GET /api/papers/{id}/attachment` | Upload / download a paper attachment (max 10 MB) |
| `POST /api/admin/check-password` | `{"password": "..."}` → which policy rules pass |

Interactive API docs: `http://localhost:8000/docs`.

## What's in the repo

```
app/                 the service (FastAPI, SQLAlchemy, prometheus-client)
app/sql/             EXAMPLE least-privilege roles for PostgreSQL / MySQL, ClickHouse DDL
tests/               pytest suite (uses SQLite, no services needed)
Dockerfile           multi-stage, non-root, with HEALTHCHECK
compose.yaml         LOCAL development only
deploy/local/        Prometheus + Grafana config for the local monitoring profile
.github/workflows/   ci.yml: lint + tests only
```

## Production architecture

```mermaid
flowchart TB
    users([Users]) -->|HTTP| ingress

    subgraph aws["AWS · eu-central-1"]
        subgraph vpc["VPC · public and private subnets"]
            subgraph public["Public subnet"]
                server["EC2 · k3s server<br/>Traefik ingress"]
                nat["EC2 · NAT instance"]
            end
            subgraph private["Private subnet"]
                agent["EC2 · k3s agent"]
            end
            server <-->|"k3s cluster traffic"| agent
            nat -. "outbound access" .-> agent

            subgraph k3s["k3s workloads"]
                ingress["Traefik Ingress"] --> appsvc["Application Service"]
                appsvc --> app["Conference Papers API<br/>Deployment · 2 pods · HPA"]
                app -->|SQL| postgres["PostgreSQL 16<br/>StatefulSet · 10 GiB PVC"]
                backup["Backup CronJob<br/>daily · 04:35 UTC"] -->|pg_dump| postgres
                app -->|/metrics| prometheus["Prometheus"]
                prometheus --> grafana["Grafana"]
                exporter["PostgreSQL exporter"] -->|"database metrics"| prometheus
                fluentbit["Fluent Bit DaemonSet"] -->|"container logs"| cloudwatch[("CloudWatch Logs")]
            end
            server --> ingress
            agent --- postgres
            agent --- app
        end
        ecr[("Amazon ECR")]
        s3[("Amazon S3 · attachments and backups")]
        secrets[("AWS Secrets Manager")]
        cloudwatch
        ecr -->|"pull image"| app
        app -->|"attachments"| s3
        backup -->|"compressed backups"| s3
        secrets -. "secret retrieval via node IAM" .-> app
        secrets -.-> postgres
    end

    developer["Developer"] --> github["GitHub Actions<br/>CI and release workflow"]
    github -->|"build and push image"| ecr
    github -. "deploy via OIDC and SSM" .-> server
    terraform["Terraform"] -->|"provisions AWS resources"| aws
```

The VPC uses `10.76.0.0/16`; the k3s server is in the public subnet and the
agent is in the private subnet. Application and database workloads run on the
cluster, with PostgreSQL data stored on a persistent volume. Dashed arrows
show management or secret-delivery paths. See [four ADRs](docs/adr/) and
[`terraform/README.md`](terraform/README.md) for implementation details.

## Deploy and operate

Review the Terraform plan and configure AWS credentials before provisioning:

```powershell
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var='use_existing_instance_profile=false'
```

The stack needs secrets populated in AWS Secrets Manager outside Terraform.
Review [`terraform/README.md`](terraform/README.md) before applying; EC2 and NAT
resources may incur charges. Kubernetes resources are in [`k8s/base.yaml`](k8s/base.yaml).

For routine debugging, inspect nodes and pods, then the app and database logs:

```sh
kubectl get nodes -o wide
kubectl -n dv-akim-shakirov-0873 get pods,deploy,svc,ingress,hpa,pvc
kubectl -n dv-akim-shakirov-0873 logs deployment/dv-akim-shakirov-0873-app
kubectl -n dv-akim-shakirov-0873 rollout status deployment/dv-akim-shakirov-0873-app
```

Check `/healthz`, `/readyz`, Prometheus targets, and CloudWatch logs when
troubleshooting. Roll back the app with:

```sh
kubectl -n dv-akim-shakirov-0873 rollout undo deployment/dv-akim-shakirov-0873-app
```

PostgreSQL role migration and its read-only privilege audit are documented in
[`docs/postgres-role-migration.md`](docs/postgres-role-migration.md). The restore
script requires a separate empty database; see its usage and evidence checklist
before running it. Current known gaps are tracked in [`REPORT.md`](REPORT.md).

## Monitoring, logging and CI

Prometheus and Grafana configuration is in [`monitoring/`](monitoring/); the
dashboard is versioned as JSON. Fluent Bit sends pod logs to CloudWatch. The CI
workflow runs tests, Gitleaks, pip-audit, Trivy and IaC checks on pull requests.
The AWS deploy/release workflow is in
[`deploy-release.yml`](.github/workflows/deploy-release.yml). It uses GitHub
OIDC for short-lived AWS credentials and SSM to deploy. Configure the role ARN,
server ID and protected production environment as described in
[`docs/cicd-runner.md`](docs/cicd-runner.md). The [`v1.3.0` deployment and
GitHub Release](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/releases/tag/v1.3.0)
succeeded. The workflow also includes weekly `SECRET_KEY` rotation through the
`maintenance` environment. A manual dispatch found a Bash/jq escaping bug
before the SSM command ran; no production secret changed. The fix is in
[PR #18](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/18)
on branch `docs/update-v1-3-status`. Its latest CI run
([run 50206027674](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/actions/runs/50206027674))
passed all four jobs: `test`, `security`, `container`, and `iac`. The PR still
needs review and merge before the rotation fix can be verified in production.

## Remaining project checks

The v1.3.0 release and its production deployment succeeded. These operational
and submission items are still open; details and evidence are tracked in the
[project report](REPORT.md):

- Merge PR #18, verify a manual weekly secret rotation, and capture its first
  scheduled run.
- Configure and verify PostgreSQL-side password-length enforcement.
- Complete EC2 host-loss recovery and 5xx alert firing/recovery drills.
- Perform a deliberate teardown or fresh deployment after reviewing the
  Terraform plan and data-retention impact.
- Export the final report as PDF.

## Project documents

- [Report draft and evidence status](REPORT.md)
- [Evidence capture checklist](docs/evidence-checklist.md)
- [Cost estimate](docs/cost.md)
- [Teardown notes](docs/teardown.md)
- [Self-hosted CD runner setup](docs/cicd-runner.md)
- [Changelog](CHANGELOG.md)
