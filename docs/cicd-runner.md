# CI/CD runner setup

`.github/workflows/deploy-release.yml` uses a self-hosted runner because AWS
Learner Lab does not allow this project to create the IAM role required for
GitHub OIDC. The runner uses the EC2 instance profile; AWS credentials are not
stored in GitHub secrets.

## Runner requirements

Register a repository runner on the k3s server with the labels `linux`, `aws`,
and `k3s-server`. Run it as a dedicated non-root user and install/configure:

- GitHub Actions runner service, restricted to this repository;
- AWS CLI with instance-profile credentials that can push to this project's
  ECR repository;
- Docker Engine with the Buildx plugin;
- `kubectl` configured for the local k3s cluster, with permission to update the
  project Deployment and read its rollout status.

Do not allow pull-request workflows to run on this runner. The workflow in
this repository only schedules it for pushes to protected `main` and version
tags. Treat write access to `main` and tag creation as production deployment
access.

## GitHub environment

Create a GitHub Environment named `production` and configure at least one
required reviewer. A `vMAJOR.MINOR.PATCH` tag waits for approval before the
build/deploy job starts. The subsequent GitHub Release is created only after
the deployment succeeds. Main-branch pushes deploy automatically to the same
cluster through the `development` environment.

## Workflow behavior

Each run builds and pushes an image tagged with the full commit SHA. Version
tag runs also push the matching semver tag; the Kubernetes Deployment always
uses the immutable commit SHA. If rollout does not complete within three
minutes, the workflow runs `kubectl rollout undo`, waits for the previous
revision, and fails the run so the failed release is visible.

The workflow file is not evidence of a working deployment by itself. Capture a
successful main-branch run, an approved tag run, the ECR tags, and app
readiness. Learner Lab instance-profile credentials expire with the lab
session, so restore the lab session before expecting a deployment to succeed.
