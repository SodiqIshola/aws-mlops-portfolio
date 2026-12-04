# GitHub Actions Workflows

This directory contains all CI/CD pipelines for the monorepo. Workflow files are prefixed by project number (`01-`, `02-`, etc.) and isolated with `paths:` filters so changes to one project never trigger unrelated pipelines.

---

## Project 01: AWS SageMaker MLOps Pipeline

### Trigger & Execution Matrix

| Workflow File | Triggers (`on:`) | Execution Behavior | Purpose |
| :--- | :--- | :--- | :--- |
| **`01-pr-validate.yml`** | `pull_request` | **Automatic** on every PR | Runs Terraform `fmt`, `validate`, **Trivy** security scan, and **Ruff** Python linting |
| **`01-ml-pipeline.yml`** | `push` + `workflow_dispatch` | **Automatic** on push to `main` (and manual button) | Provisions infra, uploads raw CSV, cleans data, trains model, and registers passing versions |
| **`01-deploy-infra.yml`** | `workflow_call` + `workflow_dispatch` | **Optional** (called by `01-ml-pipeline.yml` or manual button) | Provisions or updates Terraform infrastructure for the selected `environment` and `aws_region` |
| **`01-batch-inference.yml`** | `workflow_dispatch` | **Optional** (manual button only) | Verifies an `Approved` model in SageMaker Model Registry and outputs batch predictions to S3 |
| **`01-destroy-infra.yml`** | `workflow_call` + `workflow_dispatch` | **Optional** (manual button + typing `DESTROY`) | Tears down all AWS resources for the selected `environment` and `aws_region` |

---

## How Triggers Work in This Repo

* **Automatic (`push` / `pull_request`):** GitHub starts these workflows immediately when matching files change—used for PR quality gates and main-branch pipeline runs.
* **Manual (`workflow_dispatch`):** Adds a **"Run workflow"** button in the GitHub Actions UI with dropdown inputs (`environment`, `aws_region`) so sensitive or optional tasks (like batch scoring or infrastructure teardown) only run when explicitly triggered.
* **Reusable (`workflow_call`):** Allows `01-ml-pipeline.yml` to call `01-deploy-infra.yml` as a step and pass Terraform outputs (`s3_bucket_names`, `model_package_group_arn`) directly into downstream Python jobs.

---

## Required Repository Configuration

* **Secret `AWS_ROLE_ARN`:** IAM Role ARN configured with GitHub OIDC (`https://githubusercontent.com`) so workflows authenticate to AWS using temporary tokens instead of static access keys.
