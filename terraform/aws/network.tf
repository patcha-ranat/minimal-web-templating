# Uses the free "default VPC" that every AWS region has.
# No NAT gateway (~$32/month) and no load balancer (~$18/month) — the task gets a public IP.

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# AWS-maintained list of CloudFront IP ranges
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# Firewall for the website on var.container_port (80):
# - use_cloudfront = true : only CloudFront may connect (visitors always get HTTPS)
# - use_cloudfront = false: anyone may connect to http://<public-ip>
resource "aws_security_group" "web" {
  name        = "${local.project}-web"
  description = "Allow HTTP to the website" # keep fixed: changing it would replace the group
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = var.use_cloudfront ? [1] : []
    content {
      description     = "HTTP from CloudFront"
      from_port       = var.container_port
      to_port         = var.container_port
      protocol        = "tcp"
      prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront.id]
    }
  }

  # Without CloudFront: port 80 for the site, and port 443 so browsers that try
  # HTTPS first get an instant "refused" (nothing listens there) and fall back to
  # HTTP right away. Otherwise the HTTPS attempt hangs until it times out.
  dynamic "ingress" {
    for_each = var.use_cloudfront ? [] : [var.container_port, 443]
    content {
      description = ingress.value == var.container_port ? "HTTP from anyone (no CloudFront)" : "HTTPS attempts get refused fast so browsers fall back to HTTP"
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  egress {
    description = "Outbound (needed to download the image from ECR)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
