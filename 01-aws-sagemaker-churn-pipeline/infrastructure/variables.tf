variable "aws_region" {
  description = "AWS region where MLOps resources will be deployed"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used for naming all AWS resources in this project"
  type        = string
  default     = "housing-churn-pipeline"
}

variable "environment" {
  description = "Deployment environment (must be dev, staging, or prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, or prod."
  }
}

variable "extra_allowed_principal_arns" {
  description = "Optional list of extra IAM role/user ARNs allowed to access the S3 buckets"
  type        = list(string)
  default     = []
}
