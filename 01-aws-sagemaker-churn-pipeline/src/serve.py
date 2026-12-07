import os
import joblib
import pandas as pd
from flask import Flask, jsonify, request

app = Flask(__name__)

# SageMaker automatically extracts model.tar.gz into /opt/ml/model/ at startup
MODEL_PATH = os.path.join(os.environ.get("SM_MODEL_DIR", "/opt/ml/model"), "model.joblib")

# Expected feature columns in the exact order seen during training
EXPECTED_FEATURES = [
    "longitude",
    "latitude",
    "housing_median_age",
    "total_rooms",
    "total_bedrooms",
    "population",
    "households",
    "median_income",
    "ocean_proximity",
]

# Global variable to cache the loaded model in RAM across API requests
model = None


def get_model():
    """Lazy-loads the model once and keeps it in memory for fast subsequent predictions."""
    global model
    if model is None:
        if not os.path.exists(MODEL_PATH):
            raise FileNotFoundError(f"Model file not found at {MODEL_PATH}")
        model = joblib.load(MODEL_PATH)
    return model


@app.route("/ping", methods=["GET"])
def ping():
    """
    Required SageMaker health check endpoint.
    SageMaker pings this route periodically to verify the container is healthy and ready.
    """
    try:
        health = get_model() is not None
        return ("", 200 if health else 404)
    except Exception as e:
        return (str(e), 500)


@app.route("/invocations", methods=["POST"])
def invocations():
    """
    Required SageMaker inference endpoint.
    Receives JSON payloads from API Gateway / SageMaker and returns house price predictions.
    """
    try:
        payload = request.get_json(force=True)

        # Allow callers to send either a single house dict {...} or a batch list [{...}, {...}]
        if isinstance(payload, dict):
            records = [payload]
        elif isinstance(payload, list):
            records = payload
        else:
            return jsonify({"error": "Invalid JSON format. Expected an object or list of objects."}), 400

        # Convert JSON records into a DataFrame and align columns with training schema
        # reindex ensures any omitted optional fields (like total_bedrooms) become NaN for imputation
        df = pd.DataFrame(records).reindex(columns=EXPECTED_FEATURES)

        # Run predictions through the saved Scikit-Learn pipeline
        preds = get_model().predict(df)

        return jsonify({"predictions": preds.tolist()})

    except Exception as e:
        return jsonify({"error": str(e)}), 500


