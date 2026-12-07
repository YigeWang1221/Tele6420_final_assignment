terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state in S3 with native S3 locking (Terraform >= 1.10).
  # Values come from backend.hcl:  terraform init -backend-config=backend.hcl
  # Create the bucket first with ./bootstrap (see README).
  backend "s3" {}
}
