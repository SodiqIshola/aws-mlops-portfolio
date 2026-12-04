# ==============================================================================
# S3 BUCKETS FOR MACHINE LEARNING WORKFLOWS
# ==============================================================================
# This file creates and secures S3 storage buckets for each stage of our ML 
# pipeline (defined in `local.bucket_purposes`, such as raw, processed, and models).
#
# Key features applied to every bucket:
# - Security: Blocks all public access, encrypts files at rest (AES256), and 
#   forces encrypted HTTPS connections for data in transit.
# - Access Control: Locks buckets down so only SageMaker, Terraform CI/CD, 
#   AWS services, and approved admin/break-glass roles can access them.
# - Data & Cost Management: Keeps file history via versioning and automatically 
#   deletes old file versions after 90 days to save on storage costs.
# ==============================================================================


# Create an S3 bucket for each ML stage defined in local.bucket_purposes (e.g., raw, processed, models)
resource "aws_s3_bucket" "ml_buckets" {
  for_each = local.bucket_purposes

  # Account ID suffix guarantees global uniqueness
  bucket = "${var.project_name}-${var.environment}-${each.key}-${data.aws_caller_identity.current.account_id}"

  # Allow Terraform to empty and delete non-empty buckets during one-click teardown
  force_destroy = true

  tags = merge(local.common_tags, {
    DataStage = each.key
  })
}

# Turn on versioning to keep a history of files and protect against accidental deletes
resource "aws_s3_bucket_versioning" "ml_buckets_versioning" {
  for_each = aws_s3_bucket.ml_buckets
  bucket   = each.value.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Automatically encrypt all files saved in the buckets using standard AWS encryption (AES256)
resource "aws_s3_bucket_server_side_encryption_configuration" "ml_buckets_encryption" {
  for_each = aws_s3_bucket.ml_buckets
  bucket   = each.value.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Block all public access so no one on the internet can accidentally view or edit these buckets
resource "aws_s3_bucket_public_access_block" "ml_buckets_pab" {
  for_each = aws_s3_bucket.ml_buckets
  bucket   = each.value.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Automatically delete old file versions after 90 days to control storage costs
resource "aws_s3_bucket_lifecycle_configuration" "ml_buckets_lifecycle" {
  for_each = aws_s3_bucket.ml_buckets
  bucket   = each.value.id

  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Build the security rules (IAM policy) for each bucket
data "aws_iam_policy_document" "restrict_bucket_access" {
  for_each = aws_s3_bucket.ml_buckets

  # Rule 1: Block everyone except SageMaker, Terraform CI/CD, AWS services, root, and approved admin/break-glass roles
  statement {
    sid       = "DenyUnauthorizedAccess"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [each.value.arn, "${each.value.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "StringNotLike"
      variable = "aws:PrincipalArn"
      values = concat([
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root",
        aws_iam_role.sagemaker_execution_role.arn,
        # Converts an assumed-role session ARN to its base IAM role ARN so Terraform/CI-CD doesn't lock itself out
        replace(data.aws_caller_identity.current.arn, "/:sts::([0-9]+):assumed-role\\/([^\\/]+)\\/.*/", ":iam::$1:role/$2")
      ], var.extra_allowed_principal_arns)
    }

    # Exempt internal AWS services (like SageMaker background jobs) so they aren't blocked
    condition {
      test     = "BoolIfExists"
      variable = "aws:PrincipalIsAWSService"
      values   = ["false"]
    }
  }

  # Rule 2: Block any unencrypted connections (force HTTPS/TLS for all data transfers)
  statement {
    sid       = "EnforceTLS"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [each.value.arn, "${each.value.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# Attach the security rules above to each S3 bucket
resource "aws_s3_bucket_policy" "ml_buckets_policy" {
  for_each = aws_s3_bucket.ml_buckets
  bucket   = each.value.id
  policy   = data.aws_iam_policy_document.restrict_bucket_access[each.key].json

  # Public access block must finish applying before attaching the bucket policy
  depends_on = [aws_s3_bucket_public_access_block.ml_buckets_pab]
}
