# ==============================================================================
# TERRAFORM & PROVIDER VERSION CONSTRAINTS
# ==============================================================================
# This file locks the minimum Terraform CLI version and provider versions
# to ensure consistent deployments across local machines and CI/CD runners.
# ==============================================================================

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73.0"
    }

    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7.0"
    }
  }
}

# ==============================================================================
# AWS PROVIDER CONFIGURATION
# ==============================================================================

provider "aws" {
  # Deploy all infrastructure into the region specified in variables.tf
  region = var.aws_region
}
