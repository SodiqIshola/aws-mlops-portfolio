import io
import json
import os

import boto3
import pandas as pd
from sklearn.impute import SimpleImputer
from sklearn.model_selection import train_test_split

# ==============================================================================
# CONFIGURATION
# ==============================================================================
# Reads region from AWS_REGION (or AWS_DEFAULT_REGION), defaulting to us-east-1
AWS_REGION = os.getenv("AWS_REGION") or os.getenv("AWS_DEFAULT_REGION", "us-east-1")


def get_bucket_names():
    """Reads the S3 bucket map passed from GitHub Actions Terraform outputs."""
    raw_buckets = os.environ.get("S3_BUCKET_NAMES")
    if not raw_buckets:
        raise ValueError("Missing S3_BUCKET_NAMES environment variable.")
    return json.loads(raw_buckets)


def preprocess(region_name=AWS_REGION):
    buckets = get_bucket_names()
    raw_bucket = buckets["raw-data"]
    processed_bucket = buckets["processed-data"]

    print(f"Initializing S3 client in region: {region_name}")
    s3 = boto3.client("s3", region_name=region_name)

    # 1. Download raw CSV directly from S3 into memory
    print(f"Downloading california_housing.csv from s3://{raw_bucket}/...")
    response = s3.get_object(Bucket=raw_bucket, Key="california_housing.csv")
    df = pd.read_csv(io.BytesIO(response["Body"].read()))

    # 2. One-hot encode categorical column ('ocean_proximity') if present
    if "ocean_proximity" in df.columns:
        df = pd.get_dummies(df, columns=["ocean_proximity"], drop_first=True, dtype=int)

    # 3. Separate features (X) and target ('median_house_value')
    target_col = "median_house_value"
    X = df.drop(columns=[target_col])
    y = df[target_col]

    # 4. Split into train (80%) and test (20%) BEFORE imputing to prevent data leakage
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42
    )

    # 5. Fill missing values (e.g., 'total_bedrooms') using the training median
    imputer = SimpleImputer(strategy="median")
    X_train_clean = pd.DataFrame(imputer.fit_transform(X_train), columns=X_train.columns)
    X_test_clean = pd.DataFrame(imputer.transform(X_test), columns=X_test.columns)

    # 6. Recombine target and features (target column first)
    train_df = pd.concat([y_train.reset_index(drop=True), X_train_clean], axis=1)
    test_df = pd.concat([y_test.reset_index(drop=True), X_test_clean], axis=1)

    # 7. Upload cleaned train and test CSVs directly to the processed-data S3 bucket
    for filename, data in [("train/train.csv", train_df), ("test/test.csv", test_df)]:
        csv_buffer = io.StringIO()
        data.to_csv(csv_buffer, index=False)
        s3.put_object(
            Bucket=processed_bucket,
            Key=filename,
            Body=csv_buffer.getvalue(),
        )
        print(f"Uploaded s3://{processed_bucket}/{filename} ({len(data)} rows)")


if __name__ == "__main__":
    preprocess()
