import io
import json
import os
import tarfile
import tempfile

import boto3
import joblib
import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import mean_squared_error, r2_score

# ==============================================================================
# CONFIGURATION
# ==============================================================================
AWS_REGION = os.getenv("AWS_REGION") or os.getenv("AWS_DEFAULT_REGION", "us-east-1")

# Quality gate: Only register models in SageMaker Model Registry if R2 exceeds this score
MIN_R2_THRESHOLD = 0.75


def get_env_config():
    """Reads Terraform outputs passed from GitHub Actions environment variables."""
    raw_buckets = os.environ.get("S3_BUCKET_NAMES")
    model_group_arn = os.environ.get("MODEL_PACKAGE_GROUP_ARN")

    if not raw_buckets or not model_group_arn:
        raise ValueError("Missing S3_BUCKET_NAMES or MODEL_PACKAGE_GROUP_ARN environment variables.")

    return json.loads(raw_buckets), model_group_arn


def load_csv_from_s3(s3_client, bucket, key):
    """Downloads a CSV from S3 directly into a pandas DataFrame."""
    response = s3_client.get_object(Bucket=bucket, Key=key)
    return pd.read_csv(io.BytesIO(response["Body"].read()))


def get_sklearn_inference_image(region_name):
    """
    Builds the URI for AWS's pre-built, AWS-managed Scikit-Learn Docker image.

    Note: This does NOT create an ECR repository or charge storage fees in your
    AWS account. SageMaker Model Registry simply requires the URI of an existing
    container image that knows how to load and run our Scikit-Learn model later.
    """
    # Official AWS-owned ECR account IDs hosting public SageMaker Scikit-Learn images per region
    account_map = {
        "us-east-1": "683313688378",
        "us-east-2": "257758044811",
        "us-west-2": "246618743249",
        "ca-central-1": "341280168497",
        "eu-west-1": "141502667606",
    }

    # Fall back to the us-east-1 AWS-managed account ID if a different region is passed
    account_id = account_map.get(region_name, "683313688378")

    # Construct the full ECR container URI for the AWS-managed Scikit-Learn image
    ecr_host = f"{account_id}.dkr.ecr.{region_name}.amazonaws.com"
    return f"{ecr_host}/sagemaker-scikit-learn:1.2-1-cpu-py3"




def train_and_register(region_name=AWS_REGION):
    buckets, model_group_arn = get_env_config()
    processed_bucket = buckets["processed-data"]
    artifacts_bucket = buckets["model-artifacts"]
    output_bucket = buckets["output-data"]

    s3 = boto3.client("s3", region_name=region_name)
    sm = boto3.client("sagemaker", region_name=region_name)

    # Load cleaned train and test datasets from S3
    print(f"Loading processed datasets from s3://{processed_bucket}/...")
    train_df = load_csv_from_s3(s3, processed_bucket, "train/train.csv")
    test_df = load_csv_from_s3(s3, processed_bucket, "test/test.csv")

    # Target column is the first column ('median_house_value')
    X_train, y_train = train_df.iloc[:, 1:], train_df.iloc[:, 0]
    X_test, y_test = test_df.iloc[:, 1:], test_df.iloc[:, 0]

    # Train the Random Forest Regressor
    print("Training RandomForestRegressor...")
    model = RandomForestRegressor(n_estimators=100, max_depth=15, random_state=42, n_jobs=-1)
    model.fit(X_train, y_train)

    # Evaluate on the holdout test set
    preds = model.predict(X_test)
    rmse = float(np.sqrt(mean_squared_error(y_test, preds)))
    r2 = float(r2_score(y_test, preds))
    print(f"Evaluation Metrics -> RMSE: ${rmse:,.2f} | R2: {r2:.4f}")

    # Save evaluation report to output-data S3 bucket
    metrics_report = {"rmse": round(rmse, 2), "r2": round(r2, 4)}
    s3.put_object(
        Bucket=output_bucket,
        Key="metrics/evaluation.json",
        Body=json.dumps(metrics_report, indent=2),
    )

    # Package model.joblib into model.tar.gz (standard SageMaker artifact format)
    model_s3_key = "models/california-housing/model.tar.gz"
    with tempfile.TemporaryDirectory() as tmpdir:
        model_path = os.path.join(tmpdir, "model.joblib")
        tar_path = os.path.join(tmpdir, "model.tar.gz")

        joblib.dump(model, model_path)
        with tarfile.open(tar_path, "w:gz") as tar:
            tar.add(model_path, arcname="model.joblib")

        s3.upload_file(tar_path, artifacts_bucket, model_s3_key)

    model_artifact_uri = f"s3://{artifacts_bucket}/{model_s3_key}"
    print(f"Uploaded model artifact to {model_artifact_uri}")

    # Quality Gate: Register model in SageMaker Model Registry if R2 passes threshold
    if r2 < MIN_R2_THRESHOLD:
        print(f"Model R2 ({r2:.4f}) is below threshold ({MIN_R2_THRESHOLD}). Skipping registration.")
        return

    print(f"Registering model version in {model_group_arn}...")
    response = sm.create_model_package(
        ModelPackageGroupName=model_group_arn,
        ModelPackageDescription=f"RandomForestRegressor (RMSE={rmse:.2f}, R2={r2:.4f})",
        ModelApprovalStatus="PendingManualApproval",
        InferenceSpecification={
            "Containers": [
                {
                    "Image": get_sklearn_inference_image(region_name),
                    "ModelDataUrl": model_artifact_uri,
                }
            ],
            "SupportedContentTypes": ["text/csv"],
            "SupportedResponseMIMETypes": ["application/json"],
        },
    )
    print(f"Registered Model Package ARN: {response['ModelPackageArn']}")


if __name__ == "__main__":
    train_and_register()
