# =============================================================================
# compute/main.tf — Instância EC2 com Docker e Moodle
# =============================================================================

# Busca a AMI mais recente do Amazon Linux 2023
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

# Referencia o LabRole existente no Learn Lab (não cria IAM role)
data "aws_iam_instance_profile" "lab_role" {
  name = "LabInstanceProfile"
}

resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-key"
  public_key = var.ec2_public_key
}

resource "aws_instance" "moodle" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.ec2_instance_type
  subnet_id              = var.public_subnet_id
  vpc_security_group_ids = [var.ec2_security_group]
  key_name               = aws_key_pair.main.key_name
  iam_instance_profile   = data.aws_iam_instance_profile.lab_role.name

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  user_data = templatefile("${path.module}/user_data.sh", {
    db_host     = var.rds_endpoint
    db_port     = var.rds_port
    db_name     = var.db_name
    db_username = var.db_username
    db_password = var.db_password
  })

  tags = {
    Name = "${var.project_name}-ec2"
  }
}

# TODO: Considere adicionar um ALB e Auto Scaling Group para alta disponibilidade em produção.
