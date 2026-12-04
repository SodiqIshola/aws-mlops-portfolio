# ML Pipeline Source Code (`src/`)

This folder contains the data preprocessing and model training scripts for the California Housing ML pipeline.

## Scripts Overview

### 1. `preprocessing.py`
* **Fetches Raw Data:** Downloads `california_housing.csv` directly from the `raw-data` S3 bucket via `boto3`.
* **Encodes & Splits Safely:** One-hot encodes `ocean_proximity` and splits data into **80% train / 20% test** *before* imputing missing values (`total_bedrooms` median) to prevent data leakage.
* **Uploads Clean Data:** Saves `train/train.csv` and `test/test.csv` directly to the `processed-data` S3 bucket.

### 2. `train.py`
* **Trains Model:** Loads `train.csv` and `test.csv` from `processed-data` and trains a `RandomForestRegressor`.
* **Evaluates Performance:** Measures both **RMSE** (dollar error magnitude) and **$R^2$** (variance explained) and saves a JSON report to `output-data/metrics/evaluation.json`.
* **Packages & Uploads Artifact:** Bundles `model.joblib` into SageMaker's standard `model.tar.gz` format and uploads it to `model-artifacts`.
* **Quality Gate & Registration:** If $R^2 \ge 0.75$, registers a new version in the **SageMaker Model Registry** with status `PendingManualApproval` for downstream review and deployment.

---

## Why Run on the GitHub Actions Runner Instead of SageMaker Compute?

In large-scale production systems, teams often use an orchestration script (`run_pipeline.py`) to launch dedicated **SageMaker Processing** and **Training** containers. Here, both scripts run **100% directly on the GitHub Actions runner** for four practical reasons:

* **Zero Compute Cost:** Uses included GitHub Actions runner minutes instead of billing for EC2-backed SageMaker instances.
* **Faster Execution:** Eliminates the 2–3 minute container spin-up overhead per job.
* **Right-Sized for Dataset Scale:** The California Housing dataset (~20,000 rows) trains in seconds on a standard runner CPU.
* **Simpler Architecture:** Removes `run_pipeline.py` and the `sagemaker` SDK dependency while still leveraging **S3** for artifact storage and **SageMaker Model Registry** for model governance.

> **When to switch to SageMaker Compute:** When datasets scale to tens of gigabytes, require GPU training, or fall under strict compliance rules keeping data inside a private AWS VPC.

---

## Local Usage

```bash
export AWS_REGION="us-east-1"
export S3_BUCKET_NAMES='{"raw-data":"<raw-bucket>","processed-data":"<processed-bucket>","output-data":"<output-bucket>","model-artifacts":"<artifacts-bucket>"}'
export MODEL_PACKAGE_GROUP_ARN="<your-model-package-group-arn>"

pip install -r requirements.txt
python preprocessing.py
python train.py
```
