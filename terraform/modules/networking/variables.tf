
variable "project_name" {
  description = "Nome do projeto, usado como prefixo nos recursos"
  type        = string
}

variable "ssh_allowed_cidr" {
  description = "CIDR permitido para SSH na EC2 (use seu IP, ex: 203.0.113.10/32)"
  type        = string
}

# TODO: Adicione variável para configurar o CIDR da VPC de forma flexível.
