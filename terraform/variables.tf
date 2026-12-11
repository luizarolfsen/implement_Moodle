# =============================================================================
# variables.tf — Variáveis de entrada do projeto
# =============================================================================

variable "aws_region" {
  description = "Região AWS onde os recursos serão criados"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Nome do projeto, usado como prefixo nos recursos"
  type        = string
  default     = "moodle-challenge"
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

variable "ssh_allowed_cidr" {
  description = "CIDR permitido para SSH na EC2 (use seu IP, ex: 203.0.113.10/32)"
  type        = string
}

variable "db_username" {
  description = "Usuário do banco de dados RDS"
  type        = string
  default     = "moodle"
}

variable "db_password" {
  description = "Senha do banco de dados RDS"
  type        = string
  sensitive   = true
}

variable "db_name" {
  description = "Nome do banco de dados RDS"
  type        = string
  default     = "moodle"
}

# TODO: Adicione variáveis adicionais conforme necessário, como tags de ambiente ou configurações de Multi-AZ.
