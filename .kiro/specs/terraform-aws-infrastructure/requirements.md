# Requirements Document

## Introduction

Este documento especifica os requisitos do **Entregável 2 — Infraestrutura Terraform** do projeto *Moodle Docker AWS Challenge* (ADS 2026.2, professor Alexandre Tavares). 
### Resumo da sessão de implementação

Durante a sessão que originou esta spec, foram realizados os seguintes passos:

1. Criada a pasta `terraform/` na raiz do repositório fork.
2. Criados os arquivos raiz: `versions.tf`, `variables.tf`, `outputs.tf`, `main.tf` e `terraform.tfvars.example`.
3. `versions.tf` declara Terraform `>= 1.5` e provider AWS `~> 5.0` com região configurável via variável.
4. `variables.tf` define oito variáveis de entrada: `aws_region`, `project_name`, `ec2_instance_type`, `ec2_public_key`, `ssh_allowed_cidr`, `db_username`, `db_password` (sensitive) e `db_name`.
5. `outputs.tf` exporta `vpc_id`, `ec2_public_dns` e `rds_endpoint`.
6. `main.tf` raiz instancia os três módulos, encadeando os outputs de `networking` como inputs de `compute` e `database`.
7. **Módulo `networking`** criado com VPC `10.0.0.0/16`, subnet pública (`10.0.1.0/24`, us-east-1a), duas subnets privadas em AZs distintas (`10.0.2.0/24` us-east-1a e `10.0.3.0/24` us-east-1b), Internet Gateway, route table pública com rota default para o IGW, Security Group EC2 (ingress TCP 80 aberto e TCP 22 restrito ao CIDR do usuário) e Security Group RDS (ingress TCP 5432 somente do SG EC2).
8. **Módulo `database`** criado com `aws_db_subnet_group` abrangendo as duas subnets privadas e `aws_db_instance` PostgreSQL 15 `db.t3.micro` 20 GB gp2, `publicly_accessible = false`, `skip_final_snapshot = true`.
9. **Módulo `compute`** criado com data source para a AMI mais recente do Amazon Linux 2023, data source para `LabInstanceProfile` (sem criar IAM resource), `aws_key_pair`, `aws_instance` `t3.micro` com `user_data` via `templatefile()`, e `user_data.sh` que instala Docker via `dnf`, instala Docker Compose v2, escreve `.env` com as credenciais do RDS e sobe `bitnami/moodle:4` via `docker compose up -d`.
10. `terraform init` executado com sucesso (provider AWS v5.100.0 instalado).
11. `terraform validate` passou: "Success! The configuration is valid."
12. `terraform plan` produziu "Plan: 13 to add, 0 to change, 0 to destroy." com os três outputs listados.

### Restrições do AWS Learn Lab respeitadas

- Nenhum recurso IAM criado pelo Terraform (`aws_iam_role`, `aws_iam_role_policy`, `aws_iam_instance_profile`); a LabRole é referenciada via `data "aws_iam_instance_profile"`.
- Sem recursos de Route 53, ACM ou CloudFront.
- RDS com `publicly_accessible = false`.
- Acesso SSH restrito ao CIDR informado pelo usuário.

---

## Glossary

- **Terraform_Root**: Configuração raiz localizada em `terraform/`, responsável por instanciar os três módulos e exportar outputs.
- **Networking_Module**: Módulo Terraform em `terraform/modules/networking/` que provisiona VPC, subnets, IGW, route tables e security groups.
- **Compute_Module**: Módulo Terraform em `terraform/modules/compute/` que provisiona a instância EC2 com Docker e Moodle.
- **Database_Module**: Módulo Terraform em `terraform/modules/database/` que provisiona o RDS PostgreSQL.
- **EC2_Instance**: Instância AWS EC2 `t3.micro` que hospeda o container Moodle.
- **RDS_Instance**: Instância AWS RDS PostgreSQL 15 `db.t3.micro` que armazena os dados do Moodle.
- **VPC**: Virtual Private Cloud AWS com CIDR `10.0.0.0/16`.
- **User_Data_Script**: Script bash `user_data.sh` executado no primeiro boot da EC2 para instalar Docker e subir o Moodle.
- **LabInstanceProfile**: Perfil IAM pré-existente no AWS Learn Lab, referenciado via data source.
- **AMI**: Amazon Machine Image; aqui, a imagem mais recente do Amazon Linux 2023 `x86_64`.

---

## Requirements

### Requirement 1: Estrutura de módulos Terraform

**User Story:** Como avaliadora, quero que cada módulo tenha os três arquivos obrigatórios preenchidos, para que a estrutura do projeto siga as convenções Terraform e possa ser avaliada por critério.

#### Acceptance Criteria

1. THE Networking_Module SHALL contain the files `main.tf`, `variables.tf`, and `outputs.tf`, each with at least one resource or variable declaration.
2. THE Compute_Module SHALL contain the files `main.tf`, `variables.tf`, and `outputs.tf`, each with at least one resource or variable declaration.
3. THE Database_Module SHALL contain the files `main.tf`, `variables.tf`, and `outputs.tf`, each with at least one resource or variable declaration.
4. WHEN `terraform validate` is executed against the Terraform_Root, THE Terraform_Root SHALL exit with status 0 and print "Success! The configuration is valid."

---

### Requirement 2: Módulo Networking — VPC e subnets

**User Story:** Como engenheira de infraestrutura, quero que a VPC tenha subnets públicas e privadas em pelo menos duas Availability Zones, para que o subnet group do RDS seja válido e a EC2 possa acessar a internet.

#### Acceptance Criteria

1. THE Networking_Module SHALL create an `aws_vpc` resource with CIDR block `10.0.0.0/16` and `enable_dns_hostnames = true`.
2. THE Networking_Module SHALL create at least one public subnet with `map_public_ip_on_launch = true` in Availability Zone `us-east-1a`.
3. THE Networking_Module SHALL create at least two private subnets in distinct Availability Zones (`us-east-1a` and `us-east-1b`) with no public IP assignment.
4. THE Networking_Module SHALL output `vpc_id`, `public_subnet_id`, and `private_subnet_ids` so that Compute_Module and Database_Module can consume them.

---

### Requirement 3: Módulo Networking — Internet Gateway e roteamento público

**User Story:** Como engenheira de infraestrutura, quero que a subnet pública tenha rota para a internet via Internet Gateway, para que a EC2 possa baixar pacotes e ser acessada via HTTP.

#### Acceptance Criteria

1. THE Networking_Module SHALL create an `aws_internet_gateway` attached to the VPC.
2. THE Networking_Module SHALL create an `aws_route_table` with a default route (`0.0.0.0/0`) pointing to the Internet Gateway.
3. THE Networking_Module SHALL create an `aws_route_table_association` linking the public subnet to the public route table.

---

### Requirement 4: Módulo Networking — Security Groups

**User Story:** Como engenheira de segurança, quero que o Security Group da EC2 permita apenas HTTP público e SSH restrito, e que o Security Group do RDS aceite conexões apenas da EC2, para que a superfície de ataque seja mínima.

#### Acceptance Criteria

1. THE Networking_Module SHALL create an `aws_security_group` for the EC2_Instance that allows inbound TCP port 80 from `0.0.0.0/0`.
2. THE Networking_Module SHALL create an `aws_security_group` for the EC2_Instance that allows inbound TCP port 22 only from the CIDR value provided in the `ssh_allowed_cidr` variable.
3. THE Networking_Module SHALL create an `aws_security_group` for the RDS_Instance that allows inbound TCP port 5432 only from the EC2 Security Group (source group reference, not a CIDR).
4. THE Networking_Module SHALL output `ec2_security_group_id` and `rds_security_group_id` for consumption by other modules.

---

### Requirement 5: Módulo Compute — EC2 com Amazon Linux 2023

**User Story:** Como engenheira de infraestrutura, quero que a EC2 use a AMI mais recente do Amazon Linux 2023 e o perfil IAM do Learn Lab, para que a instância seja compatível com o ambiente de avaliação e possa acessar serviços AWS sem credenciais embutidas.

#### Acceptance Criteria

1. THE Compute_Module SHALL use a `data "aws_ami"` source filtering for `al2023-ami-*-x86_64` with `owners = ["amazon"]` and `most_recent = true` to resolve the AMI ID.
2. THE Compute_Module SHALL create an `aws_instance` of type `t3.micro` using the AMI resolved by the data source.
3. THE Compute_Module SHALL reference `LabInstanceProfile` via `data "aws_iam_instance_profile"` and assign it to the EC2_Instance without creating any `aws_iam_*` resource.
4. THE Compute_Module SHALL place the EC2_Instance in the public subnet and attach the EC2 Security Group received as input variables.
5. THE Compute_Module SHALL output `ec2_public_dns` for use by the Terraform_Root.

---

### Requirement 6: Módulo Compute — User Data e inicialização do Moodle

**User Story:** Como engenheira de deploy, quero que o `user_data.sh` instale Docker e suba o Moodle automaticamente no primeiro boot, para que a aplicação esteja disponível na porta 80 sem intervenção manual.

#### Acceptance Criteria

1. THE Compute_Module SHALL pass the `user_data.sh` script to the EC2_Instance via `templatefile()`, interpolating the variables `db_host`, `db_port`, `db_name`, `db_username`, and `db_password`.
2. THE User_Data_Script SHALL install Docker using `dnf` and enable the Docker service via `systemctl`.
3. THE User_Data_Script SHALL install Docker Compose v2 as a CLI plugin at `/usr/local/lib/docker/cli-plugins/docker-compose`.
4. THE User_Data_Script SHALL write a `.env` file at `/opt/moodle/.env` containing the RDS connection parameters interpolated from Terraform variables.
5. THE User_Data_Script SHALL write a `docker-compose.yml` at `/opt/moodle/docker-compose.yml` that runs the `bitnami/moodle:4` image on port `80:8080` with `restart: unless-stopped`.
6. THE User_Data_Script SHALL execute `docker compose up -d` from `/opt/moodle` to start the Moodle container.
7. IF an error occurs during any step of the User_Data_Script, THEN THE User_Data_Script SHALL abort execution and write the error to `/var/log/user-data.log`.

---

### Requirement 7: Módulo Database — RDS PostgreSQL 15

**User Story:** Como engenheira de banco de dados, quero que o RDS PostgreSQL 15 esteja em subnets privadas em duas AZs e não seja acessível publicamente, para que os dados do Moodle fiquem protegidos de acesso externo.

#### Acceptance Criteria

1. THE Database_Module SHALL create an `aws_db_subnet_group` using at least two private subnet IDs in distinct Availability Zones.
2. THE Database_Module SHALL create an `aws_db_instance` with `engine = "postgres"`, `engine_version = "15"`, and `instance_class = "db.t3.micro"`.
3. THE Database_Module SHALL configure the RDS_Instance with `allocated_storage = 20`, `storage_type = "gp2"`, and `publicly_accessible = false`.
4. THE Database_Module SHALL set `skip_final_snapshot = true` to allow destruction without a final snapshot in the lab environment.
5. THE Database_Module SHALL output `rds_endpoint` and `rds_port` for consumption by the Compute_Module.

---

### Requirement 8: Configuração raiz — variáveis e outputs

**User Story:** Como avaliadora, quero que o módulo raiz exponha as variáveis necessárias e os outputs corretos, para que a infraestrutura seja configurável e os endpoints sejam verificáveis após o apply.

#### Acceptance Criteria

1. THE Terraform_Root SHALL declare the variable `db_password` with `sensitive = true` to prevent exposure in plan output.
2. THE Terraform_Root SHALL declare the variable `ssh_allowed_cidr` without a default value, requiring explicit input.
3. THE Terraform_Root SHALL output `vpc_id` sourced from `module.networking.vpc_id`.
4. THE Terraform_Root SHALL output `ec2_public_dns` sourced from `module.compute.ec2_public_dns`.
5. THE Terraform_Root SHALL output `rds_endpoint` sourced from `module.database.rds_endpoint`.
6. WHEN `terraform plan` is executed with valid variable values, THE Terraform_Root SHALL report a plan of exactly 13 resources to add and 0 to change or destroy.

---

### Requirement 9: Restrições do AWS Learn Lab

**User Story:** Como aluna operando no AWS Learn Lab, quero que o código Terraform não tente criar recursos IAM nem serviços bloqueados pelo lab, para que o apply não falhe por falta de permissões.

#### Acceptance Criteria

1. THE Terraform_Root SHALL NOT contain any `resource "aws_iam_role"`, `resource "aws_iam_role_policy"`, or `resource "aws_iam_instance_profile"` blocks.
2. THE Terraform_Root SHALL NOT contain any `resource "aws_route53_*"`, `resource "aws_acm_*"`, or `resource "aws_cloudfront_*"` blocks.
3. THE Compute_Module SHALL reference the pre-existing `LabInstanceProfile` exclusively via `data "aws_iam_instance_profile"`.
4. THE Terraform_Root SHALL configure the AWS provider with `region = var.aws_region` defaulting to `"us-east-1"`.
