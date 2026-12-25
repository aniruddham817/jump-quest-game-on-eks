terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Uncomment and fill in to keep state in S3 with DynamoDB locking.
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "jump-quest-game-on-eks/terraform.tfstate"
  #   region         = "ap-south-1"
  #   dynamodb_table = "your-terraform-lock-table"
  #   encrypt        = true
  # }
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
