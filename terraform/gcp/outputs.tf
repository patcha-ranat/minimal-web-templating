output "website_url" {
  description = "The link to share. It never changes."
  value       = google_cloud_run_v2_service.web.uri
}

output "image_repo" {
  description = "Where the deploy script pushes the Docker image"
  value       = local.image_repo
}

output "service_name" {
  value = google_cloud_run_v2_service.web.name
}

output "region" {
  value = var.region
}

output "app" {
  description = "Which app this workspace deploys (apps/<app>/)"
  value       = local.app
}

output "project_id" {
  value = var.project_id
}
