# AWS SageMaker MLOps Infrastructure (Terraform)

This repository contains the Terraform Infrastructure-as-Code (IaC) foundation for an end-to-end Machine Learning workflow on AWS. It provisions isolated S3 data stages, a least-privilege SageMaker execution role, a Model Registry group, and proactive CloudWatch monitoring—designed to be orchestrated by external CI/CD pipelines such as GitHub Actions.

---

## Architecture & File Structure

```text
terraform/
├── providers.tf    # Terraform version constraints, backend, and AWS provider config
├── locals.tf       # Reusable local values (S3 bucket stages and common resource tags)
├── variables.tf    # Input variables for environment, naming, and IAM overrides
├── s3.tf           # Versioned, encrypted S3 buckets with zero-trust bucket policies
├── iam.tf          # Least-privilege SageMaker execution role and scoped permissions
├── sagemaker.tf    # SageMaker Model Package Group for model versioning and governance
├── monitoring.tf   # Pre-created CloudWatch log groups (30-day retention) and SNS alerts
└── outputs.tf      # Exported bucket names and ARNs for CI/CD and Python ML scripts
```

---

## Key Security & Design Highlights

* **Zero-Trust S3 Bucket Policies (`s3.tf`):** Blocks all public access, enforces AES256 encryption at rest, requires HTTPS/TLS (`aws:SecureTransport`) for all data in transit, and explicitly denies access to any principal outside of SageMaker, AWS services, the Terraform runner, and approved admin roles.
* **CI/CD Self-Lockout Protection (`s3.tf`):** Dynamically normalizes `data.aws_caller_identity.current.arn` so automated runners (e.g., GitHub Actions OIDC roles) do not lock themselves out of future `terraform plan` or `apply` runs.
* **Least-Privilege IAM (`iam.tf`):** Grants SageMaker read-only access to `raw-data` to protect source datasets from accidental modification, while scoping read/write access strictly to working and artifact buckets.
* **Cost-Controlled Observability (`monitoring.tf`):** Pre-creates `/aws/sagemaker/TrainingJobs` and `/aws/sagemaker/ProcessingJobs` log groups with a 30-day retention policy to prevent indefinite log storage costs and ensure clean `terraform destroy` teardowns.

---

## Prerequisites

* [Terraform](https://hashicorp.com) `>= 1.5.0`
* [AWS CLI](https://amazon.com) configured with credentials permitted to manage S3, IAM, SageMaker, CloudWatch, and SNS

---

## Inputs

| Name | Description | Type | Default | Required |
| :--- | :--- | :--- | :--- | :---: |
| `project_name` | Project prefix used for naming AWS resources | `string` | n/a | Yes |
| `environment` | Deployment environment (e.g., `dev`, `staging`, `prod`) | `string` | `"dev"` | No |
| `aws_region` | AWS region where resources will be deployed | `string` | `"us-east-1"` | No |
| `extra_allowed_principal_arns` | Additional IAM/SSO/break-glass role ARNs allowed to access S3 buckets | `list(string)` | `[]` | No |

---

## Outputs

These outputs are consumed directly by downstream ML training scripts and GitHub Actions workflows:

| Name | Description |
| :--- | :--- |
| `s3_bucket_names` | Map of created S3 bucket names keyed by stage (`raw-data`, `processed-data`, `output-data`, `model-artifacts`) |
| `sagemaker_role_arn` | ARN of the IAM execution role assumed by SageMaker jobs |
| `model_package_group_arn` | ARN of the SageMaker Model Package Group used to register trained models |

---

## Usage

1. **Initialize Terraform:**
   ```bash
   terraform init
   ```

2. **Preview the infrastructure changes:**
   ```bash
   terraform plan -var="project_name=mlops-pipeline" -var="environment=dev"
   ```

3. **Deploy the infrastructure:**
   ```bash
   terraform apply -var="project_name=mlops-pipeline" -var="environment=dev"
   ```

4. **Retrieve outputs for CI/CD or Python scripts:**
   ```bash
   terraform output -json
   ```

5. **Tear down resources when finished:**
   ```bash
   terraform destroy -var="project_name=mlops-pipeline" -var="environment=dev"
   ```
