# ==============================================================================
# CLOUDWATCH LOGS & ALARMS FOR SAGEMAKER
# ==============================================================================
# This file creates environment-isolated CloudWatch log groups and failure
# alerts for our ML pipeline.
#
# Why pre-create these resources?
# - Multi-Env Isolation: Prefixing log groups with project + environment prevents
#   collisions when deploying dev, staging, and prod in the same AWS region.
# - Cost Control: Enforces a 30-day log expiration (auto-created logs never expire).
# - Observability: Sends SNS alerts if a SageMaker job fails.
# ==============================================================================

# Log group for training jobs (isolated by project and environment)
resource "aws_cloudwatch_log_group" "sagemaker_training_logs" {
  name              = "/aws/sagemaker/${var.project_name}/${var.environment}/training-jobs"
  retention_in_days = 30
  tags              = local.common_tags
}

# Log group for data processing jobs (isolated by project and environment)
resource "aws_cloudwatch_log_group" "sagemaker_processing_logs" {
  name              = "/aws/sagemaker/${var.project_name}/${var.environment}/processing-jobs"
  retention_in_days = 30
  tags              = local.common_tags
}

# SNS topic to send notifications when an ML job fails (encrypted with default AWS SNS key)
resource "aws_sns_topic" "ml_alerts" {
  name              = "${var.project_name}-${var.environment}-ml-alerts"
  kms_master_key_id = "alias/aws/sns"
  tags              = local.common_tags
}


# CloudWatch alarm triggered whenever a SageMaker training job fails
resource "aws_cloudwatch_metric_alarm" "training_job_failed" {
  alarm_name          = "${var.project_name}-${var.environment}-sagemaker-training-failed"
  alarm_description   = "Triggers when a SageMaker training job fails in ${var.environment}"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "TrainingJobsFailed"
  namespace           = "AWS/SageMaker"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.ml_alerts.arn]
  tags          = local.common_tags
}
