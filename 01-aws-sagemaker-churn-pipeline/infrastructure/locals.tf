
# ==============================================================================
# SHARED DATA SOURCES & LOCAL VALUES
# ==============================================================================
# This file defines reusable values and metadata used across multiple Terraform
# files, keeping naming conventions, bucket stages, and tags centralized.
# ==============================================================================

# Fetch the current AWS account ID and caller ARN (used for unique S3 bucket names and IAM policies)
data "aws_caller_identity" "current" {}

locals {
  # The four S3 storage stages created for our ML pipeline
  bucket_purposes = toset([
    "raw-data",
    "processed-data",
    "output-data",
    "model-artifacts"
  ])

  # Standard tags automatically applied to every AWS resource for cost tracking and organization
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
