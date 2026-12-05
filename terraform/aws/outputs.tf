output "website_url" {
  description = "The link to share"
  value = (var.use_cloudfront
    ? "https://${aws_cloudfront_distribution.site[0].domain_name}"
  : "http://<public-ip>  (run ./scripts/aws/site-url.sh to see it)")
}

output "ecr_repository_url" {
  description = "Where the deploy script pushes the Docker image"
  value       = aws_ecr_repository.app.repository_url
}

output "ecs_cluster" {
  value = aws_ecs_cluster.main.name
}

output "ecs_service" {
  value = aws_ecs_service.app.name
}

output "cloudfront_distribution_id" {
  description = "Used by the deploy script to refresh the CloudFront cache"
  value       = one(aws_cloudfront_distribution.site[*].id)
}

output "update_origin_function" {
  description = "Lambda that points CloudFront at the running container"
  value       = one(aws_lambda_function.update_origin[*].function_name)
}

output "region" {
  value = var.region
}

output "app" {
  description = "Which app this workspace deploys (apps/<app>/)"
  value       = local.app
}
