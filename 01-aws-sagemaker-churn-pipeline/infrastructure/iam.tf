# ==============================================================================
# IAM ROLE & PERMISSIONS FOR SAGEMAKER
# ==============================================================================
# This file creates the execution role that Amazon SageMaker assumes to run 
# ML jobs on our behalf. It follows least-privilege security:
# - S3 Access: Reads raw data (read-only) and writes to working/model buckets.
# - Monitoring: Writes logs only to pre-created CloudWatch log groups and 
#   publishes metrics only to SageMaker namespaces.
# - Model Registry: Registers and updates trained models in our package group.
# - Containers: Pulls ML Docker images from Amazon ECR.
# ==============================================================================

# Allow the AWS SageMaker service to assume this IAM role
data "aws_iam_policy_document" "sagemaker_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["sagemaker.amazonaws.com"]
    }
  }
}

# Create the main IAM execution role for SageMaker
resource "aws_iam_role" "sagemaker_execution_role" {
  name               = "${var.project_name}-${var.environment}-sagemaker-role"
  assume_role_policy = data.aws_iam_policy_document.sagemaker_assume_role.json
  tags               = local.common_tags
}

# Build the least-privilege permission rules for SageMaker
data "aws_iam_policy_document" "sagemaker_permissions" {
  # Allow SageMaker to list files in all 4 project S3 buckets
  statement {
    sid       = "ListProjectBuckets"
    effect    = "Allow"
    actions   = ["s3:GetBucketLocation", "s3:ListBucket"]
    resources = [for b in aws_s3_bucket.ml_buckets : b.arn]
  }

  # Allow read-only access to raw-data so ML jobs cannot modify or delete source files
  statement {
    sid       = "ReadRawData"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.ml_buckets["raw-data"].arn}/*"]
  }

  # Allow read and write access to processed data, outputs, and saved models
  statement {
    sid     = "ReadWriteWorkingBuckets"
    effect  = "Allow"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [
      "${aws_s3_bucket.ml_buckets["processed-data"].arn}/*",
      "${aws_s3_bucket.ml_buckets["output-data"].arn}/*",
      "${aws_s3_bucket.ml_buckets["model-artifacts"].arn}/*",
    ]
  }

  # Allow SageMaker to write logs ONLY to our pre-created CloudWatch log groups
  statement {
    sid    = "CloudWatchLogging"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [
      "${aws_cloudwatch_log_group.sagemaker_training_logs.arn}:*",
      "${aws_cloudwatch_log_group.sagemaker_processing_logs.arn}:*"
    ]
  }

  # Allow SageMaker to publish performance metrics to CloudWatch (scoped to SageMaker namespace)
  statement {
    sid       = "CloudWatchMetrics"
    effect    = "Allow"
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["AWS/SageMaker", "/aws/sagemaker/TrainingJobs", "/aws/sagemaker/ProcessingJobs"]
    }
  }

  # Allow SageMaker to register and manage model versions in our Model Package Group
  statement {
    sid    = "ModelRegistryAccess"
    effect = "Allow"
    actions = [
      "sagemaker:CreateModelPackage",
      "sagemaker:DescribeModelPackage",
      "sagemaker:DescribeModelPackageGroup",
      "sagemaker:ListModelPackages",
      "sagemaker:UpdateModelPackage"
    ]
    resources = [
      aws_sagemaker_model_package_group.model_group.arn,
      "${aws_sagemaker_model_package_group.model_group.arn}/*"
    ]
  }
}

# Create the custom IAM policy from the rules above
resource "aws_iam_policy" "sagemaker_custom_policy" {
  name        = "${var.project_name}-${var.environment}-sagemaker-policy"
  description = "Least-privilege S3, CloudWatch, and Model Registry permissions for SageMaker"
  policy      = data.aws_iam_policy_document.sagemaker_permissions.json
  tags        = local.common_tags
}

# Attach our custom policy to the SageMaker execution role
resource "aws_iam_role_policy_attachment" "attach_custom_policy" {
  role       = aws_iam_role.sagemaker_execution_role.name
  policy_arn = aws_iam_policy.sagemaker_custom_policy.arn
}

# Attach AWS's managed read-only ECR policy so SageMaker can pull ML Docker containers
resource "aws_iam_role_policy_attachment" "attach_ecr_readonly" {
  role       = aws_iam_role.sagemaker_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

