# Use a slim Python base image to keep container size small and cold starts fast
FROM python:3.11-slim

# Set the working directory inside the container
WORKDIR /opt/program

# Copy and install Python dependencies first (caches this layer unless requirements.txt changes)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy training and inference scripts into the container
COPY train.py serve.py ./

# Force Python to flush stdout/stderr immediately so logs appear in AWS CloudWatch in real time
ENV PYTHONUNBUFFERED=TRUE

# SageMaker invokes containers with either "train" (Training Job) or "serve" (Endpoint).
# This entrypoint routes "train" to train.py and "serve" to Gunicorn running Flask on port 8080.
ENTRYPOINT ["sh", "-c", "\
  if [ \"$1\" = \"train\" ]; then \
    python train.py; \
  elif [ \"$1\" = \"serve\" ]; then \
    gunicorn --bind 0.0.0.0:8080 --workers 1 --threads 4 serve:app; \
  else \
    exec \"$@\"; \
  fi", "--"]


  