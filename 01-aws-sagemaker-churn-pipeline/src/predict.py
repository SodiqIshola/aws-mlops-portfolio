import io
import json
import os
import tarfile
import tempfile

import boto3
import joblib
import pandas as pd

# ==============================================================================
# CONFIGURATION
# ==============================================================================
AWS_REGION = os.getenv("AWS_REGION") or os.getenv("AWS_DEFAULT_REGION", "us-east-1")


def get_env_config():
    """Reads bucket names and optional Model Package ARNs from environment variables."""
    raw_buckets = os.environ.get("S3_BUCKET_NAMES")
    if not raw_buckets:
        raise ValueError("Missing S3_BUCKET_NAMES environment variable.")

    model_package_arn = os.environ.get("MODEL_PACKAGE_ARN", "").strip()
    model_group_arn = os.environ.get("MODEL_PACKAGE_GROUP_ARN", "").strip()

    if not model_package_arn and not model_group_arn:
        raise ValueError("Provide either MODEL_PACKAGE_ARN or MODEL_PACKAGE_GROUP_ARN.")

    return json.loads(raw_buckets), model_package_arn, model_group_arn


def resolve_approved_model_uri(sm_client, model_package_arn, model_group_arn):
    """
    Verifies a specific Model Package ARN is 'Approved', or fetches the latest
    'Approved' model version from the Model Package Group.
    """
    if model_package_arn:
        target_arn = model_package_arn
    else:
        response = sm_client.list_model_packages(
            ModelPackageGroupName=model_group_arn,
            ModelApprovalStatus="Approved",
            SortBy="CreationTime",
            SortOrder="Descending",
            MaxResults=1,
        )
        packages = response.get("ModelPackageSummaryList", [])
        if not packages:
            raise RuntimeError(f"No 'Approved' models found in {model_group_arn}.")
        target_arn = packages[0]["ModelPackageArn"]

    # Verify approval status directly in SageMaker Model Registry
    details = sm_client.describe_model_package(ModelPackageName=target_arn)
    status = details.get("ModelApprovalStatus")

    if status != "Approved":
        raise PermissionError(
            f"Governance check failed: Model {target_arn} has status '{status}' (must be 'Approved')."
        )

    model_uri = details["InferenceSpecification"]["Containers"][0]["ModelDataUrl"]
    print(f"Verified Approved Model: {target_arn}")
    return model_uri


def run_batch_inference(region_name=AWS_REGION):
    buckets, model_package_arn, model_group_arn = get_env_config()
    processed_bucket = buckets["processed-data"]
    output_bucket = buckets["output-data"]

    s3 = boto3.client("s3", region_name=region_name)
    sm = boto3.client("sagemaker", region_name=region_name)

    # 1. Governance Check: Verify model is Approved in SageMaker Model Registry
    model_uri = resolve_approved_model_uri(sm, model_package_arn, model_group_arn)

    # 2. Download model.tar.gz from S3 and extract model.joblib
    s3_path = model_uri.replace("s3://", "")
    artifact_bucket, artifact_key = s3_path.split("/", 1)

    with tempfile.TemporaryDirectory() as tmpdir:
        tar_path = os.path.join(tmpdir, "model.tar.gz")
        s3.download_file(artifact_bucket, artifact_key, tar_path)

        with tarfile.open(tar_path, "r:gz") as tar:
            tar.extractall(path=tmpdir)

        model = joblib.load(os.path.join(tmpdir, "model.joblib"))

    # 3. Load test features from processed-data S3 bucket
    print(f"Loading test features from s3://{processed_bucket}/test/test.csv...")
    response = s3.get_object(Bucket=processed_bucket, Key="test/test.csv")
    test_df = pd.read_csv(io.BytesIO(response["Body"].read()))

    X_test = test_df.iloc[:, 1:]
    actuals = test_df.iloc[:, 0]

    # 4. Generate predictions and upload results to output-data S3 bucket
    predictions = model.predict(X_test)
    results_df = pd.DataFrame({
        "actual_median_house_value": actuals,
        "predicted_median_house_value": predictions.round(2),
    })

    csv_buffer = io.StringIO()
    results_df.to_csv(csv_buffer, index=False)
    s3.put_object(
        Bucket=output_bucket,
        Key="predictions/batch_predictions.csv",
        Body=csv_buffer.getvalue(),
    )
    print(f"Uploaded {len(results_df)} predictions to s3://{output_bucket}/predictions/batch_predictions.csv")


if __name__ == "__main__":
    run_batch_inference()
