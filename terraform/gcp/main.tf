# Google Cloud stack, one copy per app (= per Terraform workspace):
#   Visitor ── https://<app>-xxxx.asia-southeast1.run.app ──► Cloud Run (the app's container)
#                                                               ▲
#                                        image in Artifact Registry (apps/<app>/Dockerfile)
# Cloud Run gives a free, permanent HTTPS link. No load balancer, no domain, no IP to track.
#
# Nothing in here knows what the app does. The only contract with an app is:
#   - its container listens on var.container_port (80)
#   - it answers GET var.health_path (/health) with 200

locals {
  app          = terraform.workspace
  service_name = var.name_prefix == "" ? local.app : "${var.name_prefix}-${local.app}"
  image_repo   = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}/web"
}

# Stop early with a clear message instead of a confusing Google API error.
check "workspace_is_an_app" {
  assert {
    condition     = local.app != "default"
    error_message = "Select the app first: terraform workspace select -or-create <app>  (or use ./scripts/tf.sh gcp <app> ...)"
  }
}

# ---------- Turn on the Google APIs this project uses (free) ----------
resource "google_project_service" "apis" {
  for_each = toset(concat(
    ["run.googleapis.com", "artifactregistry.googleapis.com", "iam.googleapis.com"],
    var.billing_account_id == "" ? [] : ["billingbudgets.googleapis.com"],
  ))

  service            = each.value
  disable_on_destroy = false # leave them on; switching APIs off can break other things
}

# ---------- Private Docker image storage ----------
resource "google_artifact_registry_repository" "app" {
  repository_id = local.service_name
  location      = var.region
  format        = "DOCKER"
  description   = "Images for ${local.app} (apps/${local.app}/Dockerfile)"

  # Keep only the 5 newest images so storage stays inside the free 0.5 GB
  cleanup_policy_dry_run = false
  cleanup_policies {
    id     = "keep-5-newest"
    action = "KEEP"
    most_recent_versions {
      keep_count = 5
    }
  }
  cleanup_policies {
    id     = "delete-the-rest"
    action = "DELETE"
    condition {
      tag_state = "ANY"
    }
  }

  depends_on = [google_project_service.apis]

  lifecycle {
    precondition {
      condition     = local.app != "default"
      error_message = "You're in the 'default' workspace. Run: terraform workspace select -or-create <app>"
    }
    precondition {
      # Cloud Run / service-account limits: lowercase, digits, hyphens; "<name>-web" must fit in 30 chars
      condition     = can(regex("^[a-z][a-z0-9-]{0,24}[a-z0-9]$", local.service_name))
      error_message = "Service name '${local.service_name}' must be lowercase letters, digits and hyphens, start with a letter, max 26 characters. Shorten the app folder name or name_prefix."
    }
  }
}

# ---------- The container's own identity: no permissions at all ----------
# Without this, Cloud Run would run the container as the "Compute Engine default"
# account, which often has broad Editor rights. nginx only serves files, so it
# needs nothing. (Cloud Run still pulls the image and collects logs by itself.)
resource "google_service_account" "web" {
  account_id   = "${local.service_name}-web"
  display_name = "${local.app} website container (no permissions)"

  depends_on = [google_project_service.apis]
}

# ---------- The website ----------
resource "google_cloud_run_v2_service" "web" {
  name                = local.service_name
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL" # reachable from the internet
  deletion_protection = false                 # lets `terraform destroy` remove it

  template {
    service_account = google_service_account.web.email
    timeout         = "10s" # a static file never needs longer; slow/stuck clients get cut off

    scaling {
      min_instance_count = var.enabled ? var.min_instances : 0
      max_instance_count = var.max_instances
    }
    # Cost ceiling under a flood: at most max_instances × 80 requests in flight; extra requests
    # get 429 from Cloud Run instead of starting more (billed) containers. See docs/SECURITY.md.
    max_instance_request_concurrency = 80

    containers {
      image = "${local.image_repo}:latest"

      ports {
        container_port = var.container_port # same image as local Docker
      }

      # Cloud Run's front end appends the real visitor IP to X-Forwarded-For, so nginx can
      # rate-limit per visitor instead of per Google proxy (docker/default.conf.template).
      env {
        name  = "RATE_LIMIT_KEY"
        value = "$client_ip"
      }

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle          = true # only billed while answering a request
        startup_cpu_boost = true # faster cold starts
      }

      startup_probe {
        http_get {
          path = var.health_path
        }
        period_seconds    = 2
        failure_threshold = 10
      }
    }
  }

  lifecycle {
    # ./scripts/gcp/deploy.sh rolls out new versions with gcloud; don't undo them.
    ignore_changes = [
      template[0].containers[0].image,
      client,
      client_version,
    ]
  }

  depends_on = [google_project_service.apis]
}

# Anyone with the link may open the site (that's what makes it public).
# Switching `enabled` to false removes this, so visitors get "403 Forbidden".
resource "google_cloud_run_v2_service_iam_member" "public" {
  count = var.enabled ? 1 : 0

  name     = google_cloud_run_v2_service.web.name
  location = google_cloud_run_v2_service.web.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}
