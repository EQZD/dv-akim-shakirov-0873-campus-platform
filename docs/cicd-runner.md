# CI/CD authentication and setup

`.github/workflows/deploy-release.yml` builds on GitHub-hosted runners and uses
temporary AWS Learner Lab credentials. Learner Lab does not allow this project
to create the IAM role required for GitHub OIDC, so these credentials must be
refreshed after each lab login. Do not commit them, paste them into a PR, or
print them in an Actions log.

## Repository configuration

Set these repository Actions secrets from the active Learner Lab session:

- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `AWS_SESSION_TOKEN`

Set the repository Actions variable `K3S_SERVER_INSTANCE_ID` to the current
k3s server EC2 instance ID. Update it after a Terraform destroy/apply.

Before the first semver release, create a GitHub Environment named `production`
and configure a required reviewer. The `development` environment deploys main
without approval; a `vMAJOR.MINOR.PATCH` tag waits for `production` approval.

## Workflow behavior

Main pushes and manual runs build and push an image tagged with the full commit
SHA, then use SSM Run Command to deploy it. A tag run also pushes the semver
image tag, waits for approval, deploys the immutable SHA image, and creates a
GitHub Release only after the deployment succeeds. If rollout fails, the SSM
command rolls back to the previous Deployment revision and the workflow fails.

The Learner Lab session can expire before a run starts or during a build. If
AWS authentication fails, refresh the lab session, update all three GitHub
secrets, and rerun the failed workflow. Do not claim CD complete until a main
deploy and an approved tag deploy both succeed and their evidence is saved.
