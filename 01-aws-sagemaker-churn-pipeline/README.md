# End-to-End AWS SageMaker MLOps Pipeline

An automated, cost-conscious Machine Learning pipeline built with **Terraform**, **Python**, **AWS S3**, **Amazon SageMaker Model Registry**, and **GitHub Actions**. It provisions secure cloud infrastructure, cleans housing data, trains and evaluates a regression model, enforces a model approval gate, and generates batch predictions.

---

## Architecture Overview

```text
[GitHub Actions Runner]
   │
   ├── 1. Terraform IaC ──► Provisions S3 Buckets, IAM Roles, Model Registry & CloudWatch
   ├── 2. preprocessing.py ─► Reads raw-data S3 ──► Cleans & splits ──► Uploads to processed-data S3
   ├── 3. train.py ─────────► Trains Random Forest ─► Checks R² >= 0.75 ─► Registers in SageMaker Registry
   │                                                                             │
   │                                                                   [Manual Approval in AWS]
   │                                                                             │
   └── 4. predict.py ───────► Verifies 'Approved' status ──► Scores test data ──► Saves to output-data S3
```

### Key Design Decisions
* **Zero-Cost Compute & Hosting:** Preprocessing, training, and batch inference run directly on GitHub Actions runners and write results to S3—avoiding hourly charges from idle SageMaker Endpoints or EC2 instances while still using **S3** for storage and **SageMaker Model Registry** for governance.
* **Zero-Trust S3 Security:** All buckets block public access, enforce AES256 encryption at rest and HTTPS in transit, and restrict access strictly to SageMaker, AWS services, and approved IAM roles.
* **Multi-Environment Ready:** Supports `dev`, `staging`, and `prod` deployments across selectable AWS regions using Terraform `-var` overrides.

---

## Repository Structure

```text
01-aws-sagemaker-churn-pipeline/
├── data/
│   └── california_housing.csv          # Raw dataset
├── infrastructure/
│   ├── providers.tf                    # Terraform >= 1.9.0 & AWS provider setup
│   ├── locals.tf                       # Shared bucket stages and resource tags
│   ├── variables.tf                    # Validated inputs (region, project, environment)
│   ├── terraform.tfvars.example        # Optional example config for local runs
│   ├── s3.tf                           # 4 encrypted, versioned buckets with zero-trust policies
│   ├── iam.tf                          # Least-privilege SageMaker execution role
│   ├── sagemaker.tf                    # SageMaker Model Package Group (Model Registry)
│   ├── monitoring.tf                   # Environment-isolated CloudWatch log groups & SNS alerts
│   ├── outputs.tf                      # Exported bucket names & ARNs for CI/CD
│   └── .trivyignore                    # Documented security scan exceptions for demo cost control
└── src/
    ├── requirements.txt                # Python dependencies (boto3, pandas, scikit-learn, joblib)
    ├── preprocessing.py                # Cleans missing values, encodes categories & splits train/test
    ├── train.py                        # Trains Random Forest, checks R² >= 0.75 & registers model
    └── predict.py                      # Verifies Approved model & writes batch predictions to S3
```

---

## GitHub Actions Workflows

All workflows live in the root `.github/workflows/` directory and use **AWS OIDC** (no hardcoded AWS access keys):

| Workflow | Trigger | Purpose |
| :--- | :--- | :--- |
| **`01-pr-validate.yml`** | Pull Request | Runs `terraform fmt`, `terraform validate`, **Trivy** security scan, and **Ruff** Python linting |
| **`01-deploy-infra.yml`** | Reusable / Manual | Provisions AWS infrastructure for the selected `environment` and `aws_region` |
| **`01-ml-pipeline.yml`** | Manual / Push | Deploys infra, uploads raw CSV, preprocesses data, trains model, and registers passing versions |
| **`01-batch-inference.yml`** | Manual | Verifies a model is `Approved` in SageMaker Model Registry and outputs batch predictions to S3 |
| **`01-destroy-infra.yml`** | Manual | One-click teardown of all AWS resources (requires typing `DESTROY` to confirm) |

---

## Quick Start

### 1. Prerequisites
* An AWS account with an **IAM OIDC Identity Provider** configured for GitHub Actions.
* A repository secret named **`AWS_ROLE_ARN`** pointing to your GitHub Actions IAM role.

### 2. Run the Training Pipeline
1. Open the **Actions** tab in GitHub and select **`Project 01: End-to-End ML Pipeline`**.
2. Click **Run workflow**, choose your `environment` (`dev`, `staging`, `prod`) and `aws_region`, and start the run.
3. Once complete, open **Amazon SageMaker → Model Registry** in the AWS Console, review the logged metrics, and update the model version status to **`Approved`**.

### 3. Run Batch Predictions
1. Go to **Actions → `Project 01: Batch Inference (Approved Model)`**.
2. Select the target `environment` and `aws_region` (optionally paste a specific Approved `model_package_arn`), and click **Run workflow**.
3. View your scored output at `s3://<project>-<env>-output-data-<account-id>/predictions/batch_predictions.csv`.

### 4. Tear Down Resources
1. Go to **Actions → `Project 01: Destroy Infrastructure`**.
2. Select the `environment` and `aws_region`, type **`DESTROY`** in the confirmation box, and run the workflow to remove all AWS resources cleanly.
