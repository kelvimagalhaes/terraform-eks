# Backend remoto S3 com locking nativo (Terraform >= 1.10, sem DynamoDB).
#
# Configuração parcial: os valores por ambiente ficam em backend.hcl
# (não versionado — copie de backend.hcl.example):
#
#   terraform init -backend-config=backend.hcl
#
# O bucket pode ser criado com scripts/bootstrap-backend.sh.
terraform {
  backend "s3" {}
}
