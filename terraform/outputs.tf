output "vpc_id" { value = aws_vpc.this.id }
output "server_public_ip" { value = aws_instance.k3s_server.public_ip }
output "agent_private_ip" { value = aws_instance.k3s_agent.private_ip }
output "ecr_repository_url" { value = aws_ecr_repository.app.repository_url }
output "backup_bucket" { value = aws_s3_bucket.backups.bucket }
output "cloudwatch_log_group" { value = aws_cloudwatch_log_group.k3s.name }
output "database_secret_arn" { value = aws_secretsmanager_secret.db.arn }
output "grafana_url" { value = "http://${aws_instance.k3s_server.public_ip}/grafana/" }
