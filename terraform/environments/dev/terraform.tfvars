region          = "us-east-1"
project         = "eks-platform"
environment     = "dev"
cluster_version = "1.34"
vpc_cidr        = "10.0.0.0/16"

# Restrinja ao IP do escritório/VPN (ex.: ["203.0.113.10/32"]).
allowed_public_cidrs = ["0.0.0.0/0"]

# Conceda acesso ao time via IAM roles (nunca users individuais):
# access_entries = {
#   admins = {
#     principal_arn = "arn:aws:iam::111122223333:role/PlatformAdmins"
#   }
#   developers = {
#     principal_arn     = "arn:aws:iam::111122223333:role/Developers"
#     policy_arn        = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
#   }
# }
access_entries = {}
