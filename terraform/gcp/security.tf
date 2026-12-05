# Cost / abuse guard rails for one app. What protects the site and what doesn't: docs/SECURITY.md
#
# Already in main.tf:
#   - max_instances × concurrency caps how much a traffic flood can cost
#   - request timeout 10 s, container identity with zero permissions
#   - Google's front end absorbs network-level (L3/L4) DDoS for every Cloud Run service
# In the container (docker/nginx.conf): per-IP rate limit, GET/HEAD only, slow-client timeouts.

data "google_project" "this" {
  count = var.billing_account_id == "" ? 0 : 1
}

# Emails the billing admins when this app's spend passes 50 %, 90 % and 100 % of budget_amount.
# Scoped to this project and to resources labelled app=<app> (versions.tf adds that label).
resource "google_billing_budget" "app" {
  count = var.billing_account_id == "" ? 0 : 1

  billing_account = var.billing_account_id
  display_name    = "${local.service_name} monthly"

  budget_filter {
    projects = ["projects/${data.google_project.this[0].number}"]
    labels   = { app = local.app }
  }

  amount {
    specified_amount {
      units = tostring(var.budget_amount)
    }
  }

  dynamic "threshold_rules" {
    for_each = [0.5, 0.9, 1.0]
    content {
      threshold_percent = threshold_rules.value
    }
  }

  depends_on = [google_project_service.apis]
}
