# =============================================================================
# database/variables.tf — Variáveis de entrada do módulo de banco de dados
# =============================================================================

variable "project_name" {
  description = "Nome do projeto, usado como prefixo nos recursos"
  type        = string
}

variable "private_subnet_ids" {
  description = "IDs das subnets privadas para o DB subnet group"
  type        = list(string)
}

variable "rds_security_group" {
  description = "ID do security group do RDS"
  type        = string
}

variable "db_username" {
  description = "Usuário do banco de dados"
  type        = string
}

variable "db_password" {
  description = "Senha do banco de dados"
  type        = string
  sensitive   = true
}

variable "db_name" {
  description = "Nome do banco de dados"
  type        = string
}

# TODO: Adicione variável para configurar backup_retention_period em ambiente de produção.
