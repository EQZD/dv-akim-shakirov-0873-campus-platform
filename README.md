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
flowchart LR
  U[Users] --> T[Traefik ingress<br/>public k3s server]
  T --> A[Conference Papers API<br/>2+ Kubernetes pods]
  A --> P[(PostgreSQL 16<br/>private agent + PVC)]
  A --> S[(S3 attachments and backups)]
  A --> M[Prometheus]
  M --> G[Grafana]
  K[Fluent Bit on k3s nodes] --> C[CloudWatch Logs]
  TF[Terraform] --> AWS[AWS VPC, EC2, ECR, S3, Secrets Manager]
  CI[GitHub Actions CI] --> E[ECR image]
  E --> A
```

The VPC uses `10.76.0.0/16` with public and private subnets. PostgreSQL runs
inside Kubernetes on a persistent volume and has no public endpoint. Detailed
decisions are in [four ADRs](docs/adr/); AWS resource details are in
[`terraform/README.md`](terraform/README.md).

## Deploy and operate

Review the Terraform plan and configure AWS credentials before provisioning:

```powershell
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var='use_learner_lab=true'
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
A Learner Lab-compatible deploy/release workflow is proposed in [PR #14](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/14).
The self-hosted runner and protected production environment still need setup,
and no successful automated deployment has been recorded.

## Project documents

- [Report draft and evidence status](REPORT.md)
- [Evidence capture checklist](docs/evidence-checklist.md)
- [Cost estimate](docs/cost.md)
- [Teardown notes](docs/teardown.md)
- [Self-hosted CD runner setup and workflow proposal](https://github.com/EQZD/dv-akim-shakirov-0873-campus-platform/pull/14)
- [Changelog](CHANGELOG.md) (added by PR #12, pending merge)
