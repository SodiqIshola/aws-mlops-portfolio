# ==============================================================================
# SAGEMAKER MODEL REGISTRY
# ==============================================================================
# This file creates a Model Package Group in the SageMaker Model Registry.
# It acts as a central catalog to track, version, and approve trained ML models 
# before they are deployed to production.
# ==============================================================================

# Create a central model registry group to organize all versions of our trained models
resource "aws_sagemaker_model_package_group" "model_group" {
  model_package_group_name        = "${var.project_name}-${var.environment}-models"
  model_package_group_description = "Model registry group for ${var.project_name} (${var.environment})"
  tags                            = local.common_tags
}

