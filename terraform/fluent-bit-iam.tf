data "aws_caller_identity" "current" {}

# IAM role for Fluent Bit service account
resource "aws_iam_role" "fluent_bit" {
  name_prefix = "${substr(local.cluster_name, 0, 20)}-fluent-bit-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = data.aws_iam_openid_connect_provider.cluster.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(data.aws_iam_openid_connect_provider.cluster.url, "https://", "")}:sub" = "system:serviceaccount:amazon-cloudwatch:fluent-bit"
            "${replace(data.aws_iam_openid_connect_provider.cluster.url, "https://", "")}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = {
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

resource "aws_iam_role_policy" "fluent_bit_cloudwatch" {
  name_prefix = "${substr(local.cluster_name, 0, 20)}-fb-cw-"
  role        = aws_iam_role.fluent_bit.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:CreateLogGroup",
          "logs:PutLogEvents"
        ]
        Resource = [
          "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/containerinsights/${local.cluster_name}/*",
          "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/eks/${local.cluster_name}/*"
        ]
      }
    ]
  })
}