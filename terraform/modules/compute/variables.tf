# =============================================================================
# compute/variables.tf — Variáveis de entrada do módulo de computação
# =============================================================================

variable "project_name" {
  description = "Nome do projeto, usado como prefixo nos recursos"
  type        = string
}

variable "public_subnet_id" {
  description = "ID da subnet pública onde a EC2 será criada"
  type        = string
}

variable "ec2_security_group" {
  description = "ID do security group da EC2"
  type        = string
}

variable "ec2_instance_type" {
  description = "Tipo da instância EC2"
  type        = string
  default     = "t3.micro"
}

variable "ec2_public_key" {
  description = "Chave pública SSH para acesso à EC2"
  type        = string
}

variable "rds_endpoint" {
  description = "Endpoint do RDS PostgreSQL"
  type        = string
}

variable "rds_port" {
  description = "Porta do RDS PostgreSQL"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "Nome do banco de dados"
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

# TODO: Adicione variável para habilitar monitoramento CloudWatch na EC2 se necessário.
