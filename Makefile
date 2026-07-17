# ==============================================================================
# Makefile — atalhos para o ciclo de vida da infraestrutura
#
# Uso:
#   make plan ENV=dev
#   make apply ENV=prod
# ==============================================================================

.DEFAULT_GOAL := help
SHELL := /bin/bash

ENV    ?= dev
TF_DIR := terraform/environments/$(ENV)

.PHONY: help fmt fmt-check validate lint init plan apply destroy kubeconfig validate-cluster clean

help: ## Mostra esta ajuda
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

fmt: ## Formata todo o código Terraform
	terraform fmt -recursive terraform/

fmt-check: ## Verifica formatação (usado no CI)
	terraform fmt -check -diff -recursive terraform/

validate: ## Valida sintaxe e consistência do ambiente (ENV=dev|prod)
	cd $(TF_DIR) && terraform init -backend=false -input=false > /dev/null && terraform validate

lint: ## Roda tflint em todos os módulos e ambientes
	tflint --init > /dev/null && tflint --recursive

init: ## Inicializa o backend remoto do ambiente (requer backend.hcl)
	cd $(TF_DIR) && terraform init -backend-config=backend.hcl

plan: ## Gera o plano de execução do ambiente
	cd $(TF_DIR) && terraform plan -out=tfplan

apply: ## Aplica o último plano gerado (make plan antes)
	cd $(TF_DIR) && terraform apply tfplan

destroy: ## Destroi o ambiente (leia docs/09-validacao-operacao.md ANTES)
	@echo "ATENÇÃO: remova todos os Ingress/Services tipo LoadBalancer antes de destruir,"
	@echo "caso contrário ALBs/NLBs criados pelo controller ficarão órfãos e travarão a VPC."
	@read -p "Digite o nome do ambiente ($(ENV)) para confirmar: " confirm && [ "$$confirm" = "$(ENV)" ]
	cd $(TF_DIR) && terraform destroy

kubeconfig: ## Configura o kubectl para o cluster do ambiente
	aws eks update-kubeconfig \
		--name  $$(cd $(TF_DIR) && terraform output -raw cluster_name) \
		--region $$(cd $(TF_DIR) && terraform output -raw region)

validate-cluster: ## Executa a suíte de validação pós-provisionamento
	./scripts/validate-cluster.sh \
		$$(cd $(TF_DIR) && terraform output -raw cluster_name) \
		$$(cd $(TF_DIR) && terraform output -raw region)

clean: ## Remove artefatos locais do Terraform (não toca no state remoto)
	find terraform -type d -name ".terraform" -exec rm -rf {} + 2>/dev/null || true
	find terraform -type f -name "tfplan" -delete
