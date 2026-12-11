# =============================================================================
# database/outputs.tf — Valores exportados para o módulo compute
# =============================================================================

output "rds_endpoint" {
  description = "Endpoint de conexão do RDS (sem a porta)"
  value       = aws_db_instance.main.address
}

output "rds_port" {
  description = "Porta do RDS"
  value       = aws_db_instance.main.port
}

# TODO: Adicione output do nome do banco de dados se necessário para outros módulos.
