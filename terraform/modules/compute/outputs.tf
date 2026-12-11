# =============================================================================
# compute/outputs.tf — Valores exportados após criação da EC2
# =============================================================================

output "ec2_public_dns" {
  description = "DNS público da EC2 para acesso ao Moodle"
  value       = aws_instance.moodle.public_dns
}

output "ec2_instance_id" {
  description = "ID da instância EC2"
  value       = aws_instance.moodle.id
}

# TODO: Adicione output do IP público se necessário para scripts externos.
