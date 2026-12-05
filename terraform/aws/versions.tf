terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

# Main region: everything runs in Singapore
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = local.project
      App       = local.app
      ManagedBy = "terraform"
    }
  }
}

# WAF for CloudFront must live in us-east-1 (a global-service rule), whatever region the app uses
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = local.project
      App       = local.app
      ManagedBy = "terraform"
    }
  }
}
