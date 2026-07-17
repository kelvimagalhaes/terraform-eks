output "vpc_id" {
  description = "ID da VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "Bloco CIDR da VPC."
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "IDs das subnets públicas (ordenadas por AZ)."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs das subnets privadas (ordenadas por AZ)."
  value       = aws_subnet.private[*].id
}

output "nat_public_ips" {
  description = "IPs públicos dos NAT Gateways (úteis para allowlists externas)."
  value       = aws_eip.nat[*].public_ip
}
