# =============================================================================
# outputs.tf — Valores exportados após o terraform apply
# =============================================================================

output "vpc_id" {
  description = "ID da VPC criada"
  value       = module.networking.vpc_id
}

output "ec2_public_dns" {
  description = "DNS público da instância EC2 (acesso ao Moodle)"
  value       = module.compute.ec2_public_dns
}

output "rds_endpoint" {
  description = "Endpoint de conexão do RDS PostgreSQL"
  value       = module.database.rds_endpoint
}

# TODO: Adicione outputs adicionais conforme necessário, como rds_port ou ec2_instance_id.
