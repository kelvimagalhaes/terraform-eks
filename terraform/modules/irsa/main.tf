# ==============================================================================
# IRSA — IAM Role for Service Accounts
#
# Cria uma IAM role assumível exclusivamente pelas service accounts indicadas,
# via OIDC federation (sts:AssumeRoleWithWebIdentity).
#
# Anatomia da trust policy gerada:
#   - Principal : o OIDC provider do cluster.
#   - Condition "sub" : restringe a system:serviceaccount:<ns>:<sa> — somente
#     tokens emitidos para ESSAS service accounts podem assumir a role.
#   - Condition "aud" : restringe a audiência a sts.amazonaws.com, impedindo
#     reuso de tokens emitidos para outros fins.
# ==============================================================================

locals {
  # Extrai "oidc.eks.<region>.amazonaws.com/id/XXXX" do ARN do provider,
  # que é o prefixo das condition keys na trust policy.
  oidc_provider = element(split("oidc-provider/", var.oidc_provider_arn), 1)
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_provider}:sub"
      values   = [for sa in var.namespace_service_accounts : "system:serviceaccount:${sa}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_provider}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = var.role_name
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = var.policy_arns

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

resource "aws_iam_role_policy" "inline" {
  count = var.policy_json != null ? 1 : 0

  name_prefix = "${var.role_name}-"
  role        = aws_iam_role.this.id
  policy      = var.policy_json
}
