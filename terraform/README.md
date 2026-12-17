# AWS Terraform infrastructure

This stack provisions the `dv-akim-shakirov-0873` VPC (`10.76.0.0/16`), public/private subnets, a low-cost NAT instance, two `t3.small` k3s nodes, immutable ECR, encrypted/versioned S3 backups with 30-day expiration, CloudWatch logs, and placeholder Secrets Manager objects. Terraform also applies `monitoring/monitoring.yaml` to k3s through SSM: Prometheus, Fluent Bit, Grafana, its Prometheus datasource, the Conference Papers dashboard, and the `/grafana/` Ingress route are created together and removed by `terraform destroy`.

The monitoring provisioner needs the AWS CLI, the `css4003` profile (override with `aws_cli_profile`), SSM access to the k3s server, and permission to upload a temporary manifest to the backup bucket. It deletes the temporary S3 object after each run. After apply, Terraform prints `grafana_url`; open it directly without starting a port-forward session. The Grafana credentials remain in the existing Kubernetes Secret and are not written to Terraform state.

The database is intentionally not provisioned by Terraform: PostgreSQL is self-hosted in Kubernetes (Phase 3). No secret values are stored in this repository or Terraform. Populate Secrets Manager outside Terraform before production use.

The default `use_existing_instance_profile=false` creates a scoped node role/profile for an ordinary AWS account. Session Manager is preferred; SSH is disabled unless `admin_cidr` is explicitly set. Terraform also creates the GitHub OIDC deployment role; configure its ARN and the server instance ID as GitHub Actions variables after apply.

```powershell
terraform init
terraform fmt -recursive
terraform validate
terraform plan -var='use_existing_instance_profile=false'
```

Do not run `terraform apply` without reviewing the plan and explicit approval. NAT instances and EC2 incur charges; destroy the stack after demonstrations.
