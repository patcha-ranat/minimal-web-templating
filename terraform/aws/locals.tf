# Each app gets its own copy of this stack (one Terraform workspace per app).
# Nothing here knows what the app does. The only contract with an app is:
#   - its container listens on var.container_port (80)
#   - it answers GET var.health_path (/health) with 200
locals {
  app     = terraform.workspace
  project = var.name_prefix == "" ? local.app : "${var.name_prefix}-${local.app}"
}

# Stop early with a clear message instead of creating resources named "default".
check "workspace_is_an_app" {
  assert {
    condition     = local.app != "default"
    error_message = "Select the app first: terraform workspace select -or-create <app>  (or use ./scripts/tf.sh aws <app> ...)"
  }
}
