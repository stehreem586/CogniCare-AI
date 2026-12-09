# Container for Google Cloud Run / any Docker host.
#   docker build -t cognicare-emotion .
#   docker run -p 8000:8000 -e EMOTION_API_KEY=change-me cognicare-emotion
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends libsndfile1 libgl1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /srv
COPY requirements.txt .
RUN pip install --no-cache-dir torch --index-url https://download.pytorch.org/whl/cpu \
    && pip install --no-cache-dir -r requirements.txt
COPY app ./app
COPY models ./models
ENV PRELOAD_MODELS=1 PORT=8000
# Download the models at build time so the first request is fast.
RUN python -c "from app import text_model, face_model, voice_model; text_model.load(); face_model.load(); voice_model.load()"
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
