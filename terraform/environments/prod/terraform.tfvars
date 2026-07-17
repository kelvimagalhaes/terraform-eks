region          = "us-east-1"
project         = "eks-platform"
environment     = "prod"
cluster_version = "1.34"
vpc_cidr        = "10.1.0.0/16"

# ⚠️ TROQUE antes do primeiro apply: em produção o endpoint público da API
# deve ser restrito à VPN/escritório (ou desabilitado — ver docs/07-seguranca.md).
allowed_public_cidrs = ["0.0.0.0/0"]

# Acesso do time — sempre via IAM roles:
# access_entries = {
#   admins = {
#     principal_arn = "arn:aws:iam::111122223333:role/PlatformAdmins"
#   }
#   sre-oncall = {
#     principal_arn = "arn:aws:iam::111122223333:role/SREOnCall"
#     policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
#   }
# }
access_entries = {}
