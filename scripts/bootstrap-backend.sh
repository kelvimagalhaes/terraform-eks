#!/usr/bin/env bash
# ==============================================================================
# Cria o bucket S3 do state remoto do Terraform.
#
# Uso: ./scripts/bootstrap-backend.sh <nome-do-bucket> [região]
#
# O bucket é criado com versionamento (recuperação de states anteriores),
# criptografia SSE-S3 e bloqueio total de acesso público. O locking usa
# lockfile nativo do S3 (use_lockfile = true) — DynamoDB não é necessário.
# ==============================================================================
set -euo pipefail

BUCKET="${1:?Uso: $0 <nome-do-bucket> [região]}"
REGION="${2:-us-east-1}"

echo ">> Criando bucket s3://${BUCKET} em ${REGION}..."
if [ "${REGION}" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}"
else
  aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" \
    --create-bucket-configuration LocationConstraint="${REGION}"
fi

echo ">> Habilitando versionamento..."
aws s3api put-bucket-versioning --bucket "${BUCKET}" \
  --versioning-configuration Status=Enabled

echo ">> Habilitando criptografia..."
aws s3api put-bucket-encryption --bucket "${BUCKET}" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

echo ">> Bloqueando acesso público..."
aws s3api put-public-access-block --bucket "${BUCKET}" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

cat <<EOF

✅ Backend pronto. Configure terraform/environments/<env>/backend.hcl:

  bucket       = "${BUCKET}"
  key          = "eks-platform/<env>/terraform.tfstate"
  region       = "${REGION}"
  encrypt      = true
  use_lockfile = true

E rode: terraform init -backend-config=backend.hcl
EOF
