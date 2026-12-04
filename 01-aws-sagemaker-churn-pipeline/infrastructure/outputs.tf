
# ==============================================================================
# TERRAFORM OUTPUTS
# ==============================================================================
# This file exports key resource names and ARNs after Terraform finishes running.
# These values are passed into Python ML scripts, AWS CLI commands, or CI/CD 
# pipelines (like GitHub Actions) so nothing has to be hardcoded.
# ==============================================================================

# Output a map of all created S3 bucket names (e.g., raw-data, processed-data, models)
output "s3_bucket_names" {
  description = "Map of created S3 bucket names"
  value       = { for k, b in aws_s3_bucket.ml_buckets : k => b.id }
}

# Output the IAM role ARN that SageMaker jobs will assume
output "sagemaker_role_arn" {
  description = "ARN of the SageMaker execution role"
  value       = aws_iam_role.sagemaker_execution_role.arn
}

# Output the Model Package Group ARN so training pipelines know where to register models
output "model_package_group_arn" {
  description = "ARN of the SageMaker Model Package Group"
  value       = aws_sagemaker_model_package_group.model_group.arn
}
