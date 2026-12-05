# Cost / abuse guard rails for one app. What protects the site and what doesn't: docs/SECURITY.md
#
# Always on (free):
#   - AWS Shield Standard on CloudFront (network-level DDoS)
#   - fixed desired_count, no autoscaling → a flood can't multiply containers (= cost)
#   - with CloudFront, the container only accepts traffic from CloudFront (network.tf)
#   - in the container (docker/nginx.conf): per-IP rate limit, GET/HEAD only, slow-client timeouts
# Optional (variables.tf): use_waf, budget_email

# ---------- WAF in front of CloudFront ----------
resource "aws_wafv2_web_acl" "cdn" {
  count    = var.use_waf && var.use_cloudfront ? 1 : 0
  provider = aws.us_east_1

  name        = "${local.project}-cdn"
  description = "Rate limit + AWS managed protections for ${local.app}"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  # 1. One IP sending more than waf_rate_limit requests in 5 minutes is blocked for a while
  rule {
    name     = "rate-limit-per-ip"
    priority = 1
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit                 = var.waf_rate_limit
        evaluation_window_sec = 300
        aggregate_key_type    = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # 2. Known botnets, scanners and other IPs with a bad reputation (maintained by AWS)
  rule {
    name     = "aws-ip-reputation"
    priority = 2
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesAmazonIpReputationList"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "ip-reputation"
      sampled_requests_enabled   = true
    }
  }

  # 3. Requests carrying known exploit patterns (Log4Shell, path traversal, ...)
  rule {
    name     = "aws-known-bad-inputs"
    priority = 3
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "known-bad-inputs"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${local.project}-cdn"
    sampled_requests_enabled   = true
  }
}

# ---------- Budget alert (whole account) ----------
resource "aws_budgets_budget" "monthly" {
  count = var.budget_email == "" ? 0 : 1

  name         = "${local.project}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_amount)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = [50, 90, 100]
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [var.budget_email]
    }
  }

  # Early warning: AWS predicts the month will end over budget
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}
