provider "aws" {
  region = var.region

  # Toda a infraestrutura recebe estas tags — rastreabilidade de custo e ownership.
  default_tags {
    tags = local.tags
  }
}

# O provider helm autentica no cluster via `aws eks get-token` (exec plugin):
# nenhum token é gravado no state e a credencial é sempre de curta duração.
#
# Nota: como a configuração referencia outputs do módulo eks, os releases Helm
# só são instalados depois de o cluster existir — este é o padrão suportado
# para cluster e add-ons no mesmo root. Se o endpoint público for desabilitado,
# o terraform apply precisa rodar de dentro da VPC (VPN/bastion/runner de CI).
provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)

    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name, "--region", var.region]
    }
  }
}
