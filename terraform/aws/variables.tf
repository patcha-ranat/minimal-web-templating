# The app being deployed is NOT a variable: it's the Terraform workspace name.
#   terraform workspace select -or-create menu-book   (or just use ./scripts/tf.sh aws menu-book ...)
# One workspace = one app = its own ECS service, ECR repo, (CloudFront) and state. See locals.tf.

variable "name_prefix" {
  description = "Optional prefix for every AWS resource name. Empty = resources are named after the app."
  type        = string
  default     = ""
}

variable "container_port" {
  description = "Port the app's container listens on. All apps in apps/ use nginx on 80."
  type        = number
  default     = 80
}

variable "health_path" {
  description = "Path the container health check calls. Every app must answer it with 200."
  type        = string
  default     = "/health"
}

variable "region" {
  description = "AWS region for the app (Singapore)"
  type        = string
  default     = "ap-southeast-1"
}

variable "use_cloudfront" {
  description = <<-EOT
    true  = free HTTPS link https://xxxx.cloudfront.net that never changes (needs CloudFront enabled on your account).
    false = plain http://<public-ip>; the IP changes whenever the container restarts.
  EOT
  type        = bool
  default     = false
}

variable "use_spot" {
  description = "Run on Fargate Spot (about 70% cheaper; may restart occasionally). Set false for regular Fargate."
  type        = bool
  default     = true
}

variable "desired_count" {
  description = "How many copies of the website to run. 1 = on, 0 = off (saves money)."
  type        = number
  default     = 1
}

variable "image_tag" {
  description = "Docker image tag to run"
  type        = string
  default     = "latest"
}

variable "log_retention_days" {
  description = "How long to keep logs"
  type        = number
  default     = 7
}

# ---------- Security / cost guard rails (docs/SECURITY.md) ----------
variable "use_waf" {
  description = <<-EOT
    Put AWS WAF in front of CloudFront (needs use_cloudfront = true): per-IP rate limit,
    AWS's list of known-bad IPs and known-bad request patterns. About $8/month + $0.60 per million requests.
  EOT
  type        = bool
  default     = false
}

variable "waf_rate_limit" {
  description = "WAF: max requests one IP may make in 5 minutes before being blocked (a page view is ~15)."
  type        = number
  default     = 1000

  validation {
    condition     = var.waf_rate_limit >= 100
    error_message = "AWS WAF's minimum rate limit is 100 requests per 5 minutes."
  }
}

variable "budget_email" {
  description = <<-EOT
    Email for a monthly AWS budget alert (50/90/100 % of budget_amount, plus a forecast warning).
    The budget covers the WHOLE account, so set it in one app's workspace only. Empty = no budget.
  EOT
  type        = string
  default     = ""
}

variable "budget_amount" {
  description = "Monthly budget in USD for budget_email alerts"
  type        = number
  default     = 15
}
