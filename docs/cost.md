# AWS cost estimate

The design minimizes cost for Learner Lab: two `t3.small` k3s nodes, one `t3.nano` NAT instance, EBS, S3 backups and CloudWatch Logs. NAT Gateway is intentionally avoided. Actual cost depends on region, runtime hours, log volume and credits; verify current values in AWS Pricing Calculator before deployment.
