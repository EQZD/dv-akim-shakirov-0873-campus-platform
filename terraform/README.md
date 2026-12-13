# AWS Terraform infrastructure

This stack provisions the `dv-akim-shakirov-0873` VPC (`10.76.0.0/16`), public/private subnets, a low-cost NAT instance, two `t3.small` k3s nodes, immutable ECR, encrypted/versioned S3 backups with 30-day expiration, CloudWatch logs, and placeholder Secrets Manager objects.

The database is intentionally not provisioned by Terraform: PostgreSQL is self-hosted in Kubernetes (Phase 3). No secret values are stored in this repository or Terraform. Populate Secrets Manager outside Terraform before production use.

`use_learner_lab=true` uses the pre-existing `LabInstanceProfile`; `false` creates a scoped node role/profile. Session Manager is preferred; SSH is disabled unless `admin_cidr` is explicitly set.

```powershell
terraform init
terraform fmt -recursive
terraform validate
terraform plan -var='use_learner_lab=true'
```

Do not run `terraform apply` without reviewing the plan and explicit approval. NAT instances and EC2 incur charges; destroy the stack after demonstrations.
