terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state: S3 + DynamoDB locking, configured per environment via
  # backend.hcl (git-ignored). Copy backend.hcl.example to backend.hcl,
  # fill in your bucket/table, then: terraform init -backend-config=backend.hcl
  # For local validation only: terraform init -backend=false
  backend "s3" {}
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "jump-quest"
      ManagedBy = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # Two AZs is the minimum EKS accepts and enough for this game.
  azs          = slice(data.aws_availability_zones.available.names, 0, 2)
  cluster_name = "${var.name_prefix}-cluster"
}
