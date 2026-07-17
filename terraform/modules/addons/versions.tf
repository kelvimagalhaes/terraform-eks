terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
    # Fixado na série 2.x: o provider helm 3.x mudou a sintaxe de configuração
    # (blocos -> atributos). Migrar é simples, mas deve ser uma decisão explícita.
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
  }
}
