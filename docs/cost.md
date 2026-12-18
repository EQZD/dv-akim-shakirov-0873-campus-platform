# AWS cost estimate

Estimate captured on 18 December 2026 for the running stack in `eu-central-1`.
It uses a 730-hour month and public On-Demand prices, without free-tier or
account-credit offsets.

| Resource | Estimate basis | Monthly USD |
|---|---:|---:|
| 3 × Linux `t3.small` (k3s server, agent, NAT instance) | 3 × 730 h × $0.024/h | $52.56 |
| 3 × 8 GiB gp3 root volumes | 24 GiB × $0.0952/GB-month | $2.28 |
| 2 in-use public IPv4 addresses | 2 × 730 h × $0.005/h | $7.30 |
| **Baseline subtotal** | | **$62.14/month** |

The 10 GiB PostgreSQL PVC uses the agent node's local-path storage; it is not a
separate EBS volume. The subtotal excludes CloudWatch log ingestion and
storage, S3 and ECR storage/requests, Secrets Manager API calls, internet data
transfer, T3 CPU-credit surplus, snapshots, and taxes. Actual charges can be
lower when AWS credits or free-tier benefits apply. Cost Explorer data is
account-wide and may include credits, so this list-price subtotal is a
planning estimate rather than a bill forecast.

Price inputs: AWS Price List API for Linux shared `t3.small` in Frankfurt
($0.024/h) and gp3 in Frankfurt ($0.0952/GB-month), plus AWS's public IPv4
rate ($0.005 per address-hour). See [EC2 On-Demand pricing](https://aws.amazon.com/ec2/pricing/on-demand/),
[EBS pricing](https://aws.amazon.com/ebs/pricing/),
[VPC public IPv4 pricing](https://aws.amazon.com/vpc/pricing/), and the
[AWS regional price list](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/AmazonEC2/current/eu-central-1/index.json).

The calculation and live resource inventory are saved in
[`../evidence/aws-price-list-estimate-20261218.txt`](../evidence/aws-price-list-estimate-20261218.txt).
