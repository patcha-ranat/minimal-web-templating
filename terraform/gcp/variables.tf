# The app being deployed is NOT a variable: it's the Terraform workspace name.
#   terraform workspace select -or-create menu-book   (or just use ./scripts/tf.sh gcp menu-book ...)
# One workspace = one app = one Cloud Run service with its own state. See locals in main.tf.

variable "project_id" {
  description = "Your Google Cloud project ID (Console → project picker, the 'ID' column). Set it in terraform.tfvars."
  type        = string
}

variable "region" {
  description = "Where the website runs (Singapore)"
  type        = string
  default     = "asia-southeast1"
}

variable "name_prefix" {
  description = <<-EOT
    Optional prefix for every resource name. Empty = the service is named after the app.
    Example: name_prefix = "acme" and app "menu-book" → service "acme-menu-book"
    → link https://acme-menu-book-xxxxxxxxxx-as.a.run.app
  EOT
  type        = string
  default     = ""
}

variable "container_port" {
  description = "Port the app's container listens on. All apps in apps/ use nginx on 80."
  type        = number
  default     = 80
}

variable "health_path" {
  description = "Path Cloud Run calls to check the container is up. Every app must answer it with 200."
  type        = string
  default     = "/health"
}

variable "min_instances" {
  description = <<-EOT
    0 = scale to zero: free when nobody visits; the first visit after a quiet spell takes ~1-2 s.
    1 = always warm (no wait), costs roughly $5-10/month.
  EOT
  type        = number
  default     = 0
}

variable "max_instances" {
  description = "Upper limit of copies. Keeps the bill tiny even if the link gets flooded."
  type        = number
  default     = 2

  validation {
    condition     = var.max_instances >= 1 && var.max_instances <= 10
    error_message = "Keep max_instances between 1 and 10: it is the cost ceiling during a traffic flood."
  }
}

variable "enabled" {
  description = "true = site online. false = visitors get '403 Forbidden' (nothing runs, nothing billed)."
  type        = bool
  default     = true
}

# ---------- Optional: budget alert (strongly recommended) ----------
variable "billing_account_id" {
  description = <<-EOT
    Turns on a monthly budget alert for this app when set (Console → Billing → "Billing account ID",
    looks like 012345-6789AB-CDEF01). Emails go to the billing account's admins.
    Empty = no budget created by Terraform (you can still make one by hand, see docs/DEPLOY-GCP.md 1.3).
  EOT
  type        = string
  default     = ""
}

variable "budget_amount" {
  description = "Monthly amount (in the billing account's currency) that triggers alert emails at 50/90/100%."
  type        = number
  default     = 5
}
