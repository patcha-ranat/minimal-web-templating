terraform {
  required_version = ">= 1.6" # also gives `workspace select -or-create`

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

# Logs in with your `gcloud auth application-default login` credentials
provider "google" {
  project = var.project_id
  region  = var.region

  # The Budgets API needs a "quota project" when you log in as yourself (gcloud ADC)
  user_project_override = true
  billing_project       = var.project_id

  default_labels = {
    project    = local.service_name
    app        = local.app
    managed-by = "terraform"
  }
}
