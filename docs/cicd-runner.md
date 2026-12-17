# CI/CD authentication and setup

`.github/workflows/deploy-release.yml` builds on GitHub-hosted runners and uses
short-lived AWS credentials issued through GitHub OIDC. No AWS access keys are
stored in GitHub.

## Repository configuration

Apply the Terraform stack in the ordinary AWS account. It creates a GitHub
OIDC deployment role scoped to this repository's `development` and protected
`production` environments. Copy these outputs into GitHub Actions variables:

- `github_deploy_role_arn` as the repository variable `AWS_DEPLOY_ROLE_ARN`
- `k3s_server_instance_id` as the repository variable
  `K3S_SERVER_INSTANCE_ID`

Update the server ID after a Terraform destroy/apply. The role trust allows
GitHub Actions tokens only from the configured repository's two deployment
environments. Its permissions cover this stack's ECR image upload and SSM
commands to the server created by this stack.

Before the first semver release, create a GitHub Environment named `production`
and configure a required reviewer. The `development` environment deploys main
without approval; a `vMAJOR.MINOR.PATCH` tag waits for `production` approval.

## Workflow behavior

Main pushes and manual runs build and push an image tagged with the full commit
SHA, then use SSM Run Command to deploy it. A tag run also pushes the semver
image tag, waits for approval, deploys the immutable SHA image, and creates a
GitHub Release only after the deployment succeeds. If rollout fails, the SSM
command rolls back to the previous Deployment revision and the workflow fails.

The workflow checks that ECR exists and the configured server is online in SSM
before building. If either resource is missing, restore the stack with Terraform
and update the variables. Do not claim CD complete until a deploy and an
approved tag deploy both succeed and their evidence is saved.
