# Cloud & MLOps Engineering Portfolio

A collection of production-grade Infrastructure-as-Code (IaC), CI/CD automation, and Cloud/MLOps projects built with **Terraform**, **AWS**, **Python**, and **GitHub Actions**.

---

## Projects

| # | Project | Tech Stack | Highlights |
| :- | :--- | :--- | :--- |
| **01** | **[End-to-End AWS SageMaker MLOps Pipeline](./01-aws-sagemaker-churn-pipeline/)** | Terraform, AWS (S3, IAM, SageMaker, CloudWatch), Python, GitHub Actions | Zero-trust S3 bucket policies, least-privilege IAM, OIDC authentication, automated PR security scans (Trivy), SageMaker Model Registry governance, and multi-environment batch inference (`dev`/`staging`/`prod`) |
| **02** | *Upcoming Project* | *TBD* | *Placeholder for next DevOps / Cloud architecture project* |
| **03** | *Upcoming Project* | *TBD* | *Placeholder for next DevOps / Cloud architecture project* |

---

## Repository Structure

```text
.
├── .github/
│   └── workflows/                      # Monorepo CI/CD pipelines (prefixed by project)
│       ├── 01-pr-validate.yml          # PR validation (Terraform fmt/validate/Trivy + Ruff)
│       ├── 01-deploy-infra.yml         # Reusable & manual Terraform provisioning
│       ├── 01-ml-pipeline.yml          # Data preprocessing, training & model registration
│       ├── 01-batch-inference.yml      # Approved model batch scoring across environments
│       └── 01-destroy-infra.yml        # One-click infrastructure teardown
├── 01-aws-sagemaker-churn-pipeline/    # Project 01: Terraform IaC, Python ML scripts & docs
│   ├── data/
│   ├── infrastructure/
│   ├── src/
│   └── README.md
├── .gitignore                          # Centralized ignore rules for Terraform, Python & OS files
└── README.md                           # Portfolio overview
```

---

## Core Engineering Practices Used Across Projects

* **Keyless Cloud Authentication:** All GitHub Actions workflows authenticate to AWS using **OpenID Connect (OIDC)** short-lived tokens—zero static `AWS_ACCESS_KEY_ID` secrets stored in GitHub.
* **Shift-Left Security & Quality Gates:** Pull Requests run automated `terraform fmt`, `terraform validate`, **Trivy** IaC vulnerability scans, and **Ruff** Python linting before merging.
* **FinOps & Cost Control:** Architectures are designed to minimize idle cloud spend (automated S3 lifecycle rules, CloudWatch log retention limits, and batch inference over 24/7 endpoints) with one-click teardown workflows.
