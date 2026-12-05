# Only created when use_cloudfront = true.
# HTTPS with the free CloudFront address (no domain needed):
#   https://xxxx.cloudfront.net  ->  CloudFront  ->  http://ec2-x-x-x-x.<region>.compute.amazonaws.com (the container)
#
# The container's address changes every time it restarts. The Lambda in
# origin_updater.tf updates the origin below, so Terraform is told to leave it alone.

locals {
  origin_id = "fargate"
}

# Cache pages for 5 minutes at the edge: fast for visitors, almost no load on the container.
resource "aws_cloudfront_cache_policy" "site" {
  count       = var.use_cloudfront ? 1 : 0
  name        = "${local.project}-site"
  min_ttl     = 300
  default_ttl = 300
  max_ttl     = 86400

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_gzip   = true
    enable_accept_encoding_brotli = true

    cookies_config {
      cookie_behavior = "none"
    }
    headers_config {
      header_behavior = "none"
    }
    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

resource "aws_cloudfront_distribution" "site" {
  count               = var.use_cloudfront ? 1 : 0
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "${local.project} website"
  default_root_object = "index.html"
  price_class         = "PriceClass_200"                  # includes Asia edge locations
  web_acl_id          = one(aws_wafv2_web_acl.cdn[*].arn) # null unless use_waf = true

  origin {
    origin_id = local.origin_id
    # Placeholder only: the Lambda replaces it with the container's address
    # as soon as the first container starts.
    domain_name = "example.com"

    custom_origin_config {
      http_port              = var.container_port
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = local.origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.site[0].id
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # The free *.cloudfront.net HTTPS certificate
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  lifecycle {
    ignore_changes = [origin] # managed by the Lambda
    precondition {
      condition     = !var.use_waf || var.use_cloudfront
      error_message = "use_waf = true needs use_cloudfront = true (WAF attaches to CloudFront)."
    }
  }
}
