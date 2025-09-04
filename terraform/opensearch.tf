resource "aws_opensearch_domain" "main" {
  domain_name    = var.opensearch_domain_name
  engine_version = "OpenSearch_2.19"

  cluster_config {
    instance_type  = var.opensearch_instance_type
    instance_count = var.opensearch_instance_count
  }

  vpc_options {
    subnet_ids = [module.vpc.private_subnets[0]]
    security_group_ids = [aws_security_group.opensearch.id]
  }

  ebs_options {
    ebs_enabled = true
    volume_type = "gp3"
    volume_size = 20
  }

  encrypt_at_rest {
    enabled = true
  }

  node_to_node_encryption {
    enabled = true
  }

  domain_endpoint_options {
    enforce_https = true
  }

  advanced_security_options {
    enabled                        = true
    anonymous_auth_enabled         = false
    internal_user_database_enabled = true
    master_user_options {
      master_user_name     = "admin"
      master_user_password = random_password.opensearch_password.result
    }
  }

  access_policies = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "es:*"
        Principal = "*"
        Effect = "Allow"
        Resource = "arn:aws:es:${var.aws_region}:*:domain/${var.opensearch_domain_name}/*"
      }
    ]
  })

  tags = {
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

resource "random_password" "opensearch_password" {
  length  = 16
  special = true
}

resource "aws_security_group" "opensearch" {
  name_prefix = "${substr(local.cluster_name, 0, 20)}-opensearch-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [module.vpc.vpc_cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${local.cluster_name}-opensearch-sg"
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

# EKS cluster log group is automatically created by the EKS module
# when cluster_enabled_log_types is specified

# CloudWatch Log Stream for container logs
resource "aws_cloudwatch_log_group" "container_logs" {
  name              = "/aws/containerinsights/${local.cluster_name}/application"
  retention_in_days = 7

  tags = {
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

# Note: Direct CloudWatch Logs to OpenSearch streaming is deprecated
# Logs will flow: Applications -> Fluent Bit -> CloudWatch -> OpenSearch (via other methods)
# The aws_cloudwatch_log_destination with "es" vendor is no longer supported

# IAM roles for CloudWatch to OpenSearch direct streaming removed
# as the aws_cloudwatch_log_destination approach is deprecated