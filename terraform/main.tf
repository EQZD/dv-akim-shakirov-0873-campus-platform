data "aws_availability_zones" "available" { state = "available" }
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

locals { name = var.resource_prefix }

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = "${local.name}-vpc" }
}
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${local.name}-igw" }
}
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name}-public-subnet" }
}
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]
  tags              = { Name = "${local.name}-private-subnet" }
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${local.name}-public-rt" }
}
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${local.name}-private-rt" }
}
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_security_group" "web" {
  name        = "${local.name}-web-sg"
  description = "Public HTTP/HTTPS and cluster traffic"
  vpc_id      = aws_vpc.this.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${local.name}-web-sg" }
}
resource "aws_security_group" "nodes" {
  name        = "${local.name}-nodes-sg"
  description = "Private k3s node communication"
  vpc_id      = aws_vpc.this.id
  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    self      = true
  }
  ingress {
    from_port       = 6443
    to_port         = 6443
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${local.name}-nodes-sg" }
}
resource "aws_security_group_rule" "ssh" {
  count             = var.admin_cidr == "" ? 0 : 1
  type              = "ingress"
  security_group_id = aws_security_group.web.id
  protocol          = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_blocks       = [var.admin_cidr]
}
resource "aws_security_group" "db" {
  name        = "${local.name}-db-sg"
  description = "PostgreSQL VPC-only access"
  vpc_id      = aws_vpc.this.id
  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }
  tags = { Name = "${local.name}-db-sg" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${local.name}-nat-eip" }
}
resource "aws_instance" "nat" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.nat_instance_type
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  source_dest_check           = false
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = local.instance_profile
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    encrypted = true
  }
  user_data                   = <<-EOT
    #!/bin/bash
    set -euxo pipefail
    cat >/etc/sysctl.d/99-nat-forwarding.conf <<'EOF'
    net.ipv4.ip_forward=1
    EOF
    sysctl -w net.ipv4.ip_forward=1
    dnf install -y nftables
    systemctl enable --now nftables
    nft add table ip nat
    nft 'add chain ip nat postrouting { type nat hook postrouting priority srcnat; policy accept; }'
    nft add rule ip nat postrouting ip saddr ${var.vpc_cidr} oifname "ens5" masquerade
    nft list ruleset > /etc/nftables.conf
  EOT
  user_data_replace_on_change = true
  lifecycle {
    # Root-volume encryption is immutable for an existing EC2 volume; preserve
    # running instances and use the configured value when Terraform creates a replacement.
    ignore_changes = [
      root_block_device[0].encrypted,
      root_block_device[0].tags,
      metadata_options[0].http_put_response_hop_limit,
    ]
  }
  tags = { Name = "${local.name}-nat-instance" }
}
resource "aws_eip_association" "nat" {
  instance_id   = aws_instance.nat.id
  allocation_id = aws_eip.nat.id
}
resource "aws_route" "private_egress" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_instance.nat.primary_network_interface_id
}

resource "aws_secretsmanager_secret" "k3s_token" {
  name = "${local.name}/k3s-join-token"
  tags = { Name = "${local.name}-k3s-token" }
}
resource "aws_secretsmanager_secret" "db" {
  name = "${local.name}/database"
  tags = { Name = "${local.name}-database-secret" }
}
resource "aws_ecr_repository" "app" {
  name                 = "${local.name}-campus-app"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration { scan_on_push = true }
  encryption_configuration { encryption_type = "AES256" }
}
resource "aws_s3_bucket" "backups" {
  bucket = "${local.name}-backups"
  tags   = { Name = "${local.name}-backups" }
}
resource "aws_s3_bucket_public_access_block" "backups" {
  bucket                  = aws_s3_bucket.backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_versioning" "backups" {
  bucket = aws_s3_bucket.backups.id
  versioning_configuration { status = "Enabled" }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id
  rule {
    id     = "expire-backups-after-30-days"
    status = "Enabled"
    filter { prefix = "" }
    expiration { days = 30 }
  }
}
resource "aws_cloudwatch_log_group" "k3s" {
  name              = "/aws/k3s/${local.name}"
  retention_in_days = 30
  tags              = { Name = "${local.name}-cloudwatch" }
}

locals { instance_profile = var.use_existing_instance_profile ? "LabInstanceProfile" : aws_iam_instance_profile.nodes[0].name }
resource "aws_iam_role" "nodes" {
  count               = var.use_existing_instance_profile ? 0 : 1
  name                = "${local.name}-node-role"
  managed_policy_arns = ["arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"]
  assume_role_policy  = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }] })
}
resource "aws_iam_instance_profile" "nodes" {
  count = var.use_existing_instance_profile ? 0 : 1
  name  = "${local.name}-node-profile"
  role  = aws_iam_role.nodes[0].name
}
resource "aws_iam_role_policy" "nodes" {
  count = var.use_existing_instance_profile ? 0 : 1
  role  = aws_iam_role.nodes[0].id
  name  = "${local.name}-node-policy"
  policy = jsonencode({ Version = "2012-10-17", Statement = [
    { Effect = "Allow", Action = ["secretsmanager:GetSecretValue", "secretsmanager:PutSecretValue"], Resource = [aws_secretsmanager_secret.k3s_token.arn, aws_secretsmanager_secret.db.arn] },
    { Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
    { Effect = "Allow", Action = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage"], Resource = aws_ecr_repository.app.arn },
    { Effect = "Allow", Action = ["logs:CreateLogStream", "logs:DescribeLogStreams", "logs:PutLogEvents"], Resource = "${aws_cloudwatch_log_group.k3s.arn}:*" },
    { Effect = "Allow", Action = ["s3:PutObject", "s3:GetObject", "s3:ListBucket"], Resource = [aws_s3_bucket.backups.arn, "${aws_s3_bucket.backups.arn}/*"] }
  ] })
}

# GitHub Actions receives short-lived credentials through OIDC. Its trust is
# limited to this repository's development and protected production environments, and its
# permissions are limited to this stack's ECR repository and k3s server.
data "aws_caller_identity" "current" {}

data "aws_iam_openid_connect_provider" "github" {
  arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

resource "aws_iam_role" "github_deploy" {
  name = "${local.name}-github-deploy"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com" }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = [
            "${var.github_repository_subject}:environment:development",
            "${var.github_repository_subject}:environment:production",
            "${var.github_repository_subject}:environment:maintenance"
          ]
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "github_deploy" {
  name = "${local.name}-github-deploy-policy"
  role = aws_iam_role.github_deploy.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:CompleteLayerUpload", "ecr:DescribeRepositories", "ecr:InitiateLayerUpload", "ecr:PutImage", "ecr:UploadLayerPart"]
        Resource = aws_ecr_repository.app.arn
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:DescribeInstanceInformation"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:SendCommand"]
        Resource = "arn:aws:ssm:${var.aws_region}::document/AWS-RunShellScript"
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:SendCommand"]
        Resource = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/*"
        Condition = {
          StringEquals = { "ssm:resourceTag/Name" = "${local.name}-k3s-server" }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetCommandInvocation"]
        Resource = "*"
      }
    ]
  })
}

resource "aws_instance" "k3s_server" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id, aws_security_group.nodes.id]
  iam_instance_profile   = local.instance_profile
  key_name               = var.key_name
  root_block_device {
    encrypted = true
  }
  user_data                   = templatefile("${path.module}/user_data/server.sh.tftpl", { token_secret_arn = aws_secretsmanager_secret.k3s_token.arn, aws_region = var.aws_region })
  user_data_replace_on_change = true
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  tags = { Name = "${local.name}-k3s-server" }
  lifecycle {
    ignore_changes = [root_block_device[0].encrypted, root_block_device[0].tags]
  }
}
resource "aws_instance" "k3s_agent" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = local.instance_profile
  root_block_device {
    encrypted = true
  }
  user_data                   = templatefile("${path.module}/user_data/agent.sh.tftpl", { server_private_ip = aws_instance.k3s_server.private_ip, token_secret_arn = aws_secretsmanager_secret.k3s_token.arn, aws_region = var.aws_region })
  user_data_replace_on_change = true
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  tags = { Name = "${local.name}-k3s-agent" }
  lifecycle {
    ignore_changes = [root_block_device[0].encrypted, root_block_device[0].tags]
  }
}

# The k3s API is private to the nodes. Terraform deploys the monitoring
# manifests through SSM so Grafana, its datasource/dashboard, and ingress are
# applied and removed with this stack without opening the Kubernetes API.
resource "terraform_data" "monitoring" {
  input = {
    instance_id     = aws_instance.k3s_server.id
    bucket          = aws_s3_bucket.backups.bucket
    region          = var.aws_region
    profile         = var.aws_cli_profile
    manifest        = abspath("${path.module}/../monitoring/monitoring.yaml")
    manifest_sha256 = filesha256("${path.module}/../monitoring/monitoring.yaml")
    script          = abspath("${path.module}/../ops/terraform-monitoring.ps1")
  }

  triggers_replace = {
    instance_id     = aws_instance.k3s_server.id
    manifest_sha256 = filesha256("${path.module}/../monitoring/monitoring.yaml")
    script_sha256   = filesha256("${path.module}/../ops/terraform-monitoring.ps1")
  }

  depends_on = [aws_instance.k3s_agent, aws_s3_bucket.backups]

  provisioner "local-exec" {
    command     = "& '${self.input.script}' -Action apply -Region '${self.input.region}' -Profile '${self.input.profile}' -InstanceId '${self.input.instance_id}' -Bucket '${self.input.bucket}' -ManifestPath '${self.input.manifest}' -ManifestHash '${self.input.manifest_sha256}'"
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command"]
  }

  provisioner "local-exec" {
    when        = destroy
    command     = "& '${self.input.script}' -Action destroy -Region '${self.input.region}' -Profile '${self.input.profile}' -InstanceId '${self.input.instance_id}' -Bucket '${self.input.bucket}' -ManifestPath '${self.input.manifest}' -ManifestHash '${self.input.manifest_sha256}'"
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command"]
  }
}
