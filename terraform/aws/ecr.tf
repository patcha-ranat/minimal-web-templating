# Private Docker image storage (built from apps/<app>/Dockerfile)
resource "aws_ecr_repository" "app" {
  name                 = local.project
  image_tag_mutability = "MUTABLE" # allows re-pushing "latest"
  force_delete         = true      # lets `terraform destroy` remove it even with images inside

  image_scanning_configuration {
    scan_on_push = true # free basic vulnerability scan
  }

  lifecycle {
    precondition {
      condition     = local.app != "default"
      error_message = "You're in the 'default' workspace. Run: terraform workspace select -or-create <app>"
    }
    precondition {
      condition     = can(regex("^[a-z][a-z0-9-]{0,30}[a-z0-9]$", local.project))
      error_message = "Name '${local.project}' must be lowercase letters, digits and hyphens, start with a letter, max 32 characters (IAM role names add a suffix)."
    }
  }
}

# Keep only the 5 newest images so storage stays ~free
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}
