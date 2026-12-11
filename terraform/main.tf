# =============================================================================
# main.tf — Instancia os três módulos da infraestrutura
# =============================================================================

module "networking" {
  source           = "./modules/networking"
  project_name     = var.project_name
  ssh_allowed_cidr = var.ssh_allowed_cidr
}

module "database" {
  source             = "./modules/database"
  project_name       = var.project_name
  private_subnet_ids = module.networking.private_subnet_ids
  rds_security_group = module.networking.rds_security_group_id
  db_username        = var.db_username
  db_password        = var.db_password
  db_name            = var.db_name
}

module "compute" {
  source             = "./modules/compute"
  project_name       = var.project_name
  public_subnet_id   = module.networking.public_subnet_id
  ec2_security_group = module.networking.ec2_security_group_id
  ec2_instance_type  = var.ec2_instance_type
  ec2_public_key     = var.ec2_public_key
  rds_endpoint       = module.database.rds_endpoint
  rds_port           = module.database.rds_port
  db_name            = var.db_name
  db_username        = var.db_username
  db_password        = var.db_password
}

# TODO: Adicione tags globais ou variáveis adicionais conforme necessário para o ambiente de produção.
