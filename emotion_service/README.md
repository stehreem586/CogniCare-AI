# CogniCare AI — Module 2 Emotion Service

**Emotion Detection and Mental State Analysis System** (FYP proposal §7.2).
A Python FastAPI service that runs the AI models; the Flutter app sends it
text, live front-camera frames and/or a short voice note and stores the
result in Firestore.

| Feature | How it is done |
|---|---|
| **FE-1** Facial emotion + NLP text sentiment | Face (**live camera**): frames streamed ~3/s → YuNet CNN face detection → eye alignment → head-turn and quality checks → HSEmotion EfficientNet-B0 (AffectNet) → time smoothing; the check-in combines the best 6 frames. Text: ensemble of `j-hartmann/emotion-english-distilroberta-base` and `SamLowe/roberta-base-go_emotions` + dementia cue detector |
| **FE-2** Speech tone | HuBERT-large as a frozen encoder + a classifier trained on RAVDESS (`models/voice_head.joblib`, 78.4% on unseen speakers); Whisper (`openai/whisper-base.en`) transcribes the words, which go to the text model |
| **FE-3** Classify states | Six states: **happy, calm, sad, angry, anxious, confused** (`app/labels.py`) |
| **FE-4** Multimodal fusion | Late fusion weighted by model reliability × input quality × confidence, per-state coverage masks (`app/fusion.py`) |
| **FE-5** Emotion history | Flutter app: `users/{patientId}/emotionLogs` in Firestore, trend charts and caregiver insights |

## Why accuracy is better than a single model

1. **Two text models, not one.** The GoEmotions model knows *confusion* and
   *nervousness*; the DistilRoBERTa model is strong on basic emotions.
   The mixing weight (0.65) was chosen on a separate `dev` split.
2. **Dementia-specific cues.** Phrases like *"Where am I?"*, *"Who are you?"*,
   *"What day is it?"* are disorientation, which general models miss. Calm,
   low-energy wording (*"peaceful"*, *"settled"*, *"resting"*) is separated
   from excited happiness.
3. **Live camera, many frames.** The face is read continuously and the best
   frames of the last seconds are combined, so one blink or blurred frame
   cannot decide. The model was chosen on real-world photos (RAF-DB): 75.5%
   vs 63.3% for the previous model. Faces are found with a CNN detector,
   levelled by the eyes, and frames with no face are rejected instead of
   guessed; dark, blurry, small or turned faces get less weight.
4. **Voice is normalised.** Loudness normalisation (a quiet voice is not
   "sad"), silence trimming and 8-second windows; the spoken words are also
   analysed as text.
5. **Fusion uses what each modality can actually see.** The voice model has
   no "confused" class, so it does not vote on confusion.

## Measured accuracy

See [`evaluation/README.md`](evaluation/README.md) for the full method and
numbers. Re-run any time:

```
python -m evaluation.evaluate_text --dair 2000
python -m evaluation.benchmark_face_models --per-dataset 1200
python -m evaluation.evaluate_face --limit 600
python -m evaluation.train_voice      # trains + evaluates the voice classifier
```

## Run locally

```
cd emotion_service
python -m venv .venv
.venv\Scripts\activate            # macOS/Linux: source .venv/bin/activate
pip install torch --index-url https://download.pytorch.org/whl/cpu
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Open http://localhost:8000/docs to try the endpoints. The first request
downloads the models (~2.5 GB, once). Set `PRELOAD_MODELS=1` to load them at
start-up instead.

Then run the app. The Android emulator reaches your PC at `10.0.2.2:8000`
automatically; for a real phone or a deployed server pass the address:

```
flutter run --dart-define=EMOTION_API_URL=http://192.168.1.20:8000
```

If the service cannot be reached, the app still works: it analyses the text
on the phone (less accurate) and tells the user photos and voice need the
service.

## API

| Method | Path | Body |
|---|---|---|
| GET | `/health` | – |
| POST | `/analyze/text` | JSON `{"text": "..."}` |
| POST | `/analyze/face` | multipart `image` |
| POST | `/analyze/face/live` | multipart `image` (one camera frame; compact, fast answer with the face box) |
| POST | `/analyze/voice` | multipart `audio` (WAV/FLAC/OGG; the app sends 16 kHz mono WAV) |
| POST | `/analyze/multimodal` | multipart, any of `text`, `image` (repeatable: several camera frames), `audio` |

Every response has `result` (fused state, confidence, agreement,
distribution, weights), `modalities` (each modality's own result or the
reason it could not be used) and `transcript`.

## Configuration (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `EMOTION_API_KEY` | empty | If set, requests must send header `X-API-Key` (app: `--dart-define=EMOTION_API_KEY=...`) |
| `PRELOAD_MODELS` | `0` | Load all models at start-up |
| `ENABLE_ASR` | `1` | Transcribe voice notes |
| `TEXT_AUX_WEIGHT` | `0.65` | Weight of the GoEmotions model in the text ensemble |
| `WEIGHT_TEXT` / `WEIGHT_FACE` / `WEIGHT_VOICE` | `1.0` / `0.85` / `0.6` | Fusion priors |
| `FACE_ENSEMBLE` | `hse-b0-mtl:1` | Face model(s) and weights, see `app/face_model.py` |
| `MAX_FACE_FRAMES` | `8` | Most camera frames used per check-in |
| `MAX_UPLOAD_MB` | `8` | Upload limit |
| `CORS_ORIGINS` | `*` | Allowed origins for the web build |
| `TEXT_MODEL`, `TEXT_AUX_MODEL`, `VOICE_MODEL`, `ASR_MODEL` | see `app/config.py` | Swap models |

## Deploy (Google Cloud Run)

```
gcloud run deploy cognicare-emotion --source . --memory 4Gi --cpu 2 \
  --set-env-vars EMOTION_API_KEY=<secret>
```

Use the HTTPS URL it prints as `EMOTION_API_URL`.

## Privacy

Camera frames and recordings are analysed in memory and never stored, on the
server or in Firestore. Only the result (state, confidence, per-modality
scores, the typed text excerpt and the transcript) is saved to the patient's
history, which only the patient and linked caregivers can read
(`firestore.rules`).

## Limitations (proposal LI-2, LI-5)

- Face and voice accuracy drop in poor lighting and background noise; the
  service lowers their weight when it detects this, but cannot fix it.
- The models are trained on general adult data, not on people with
  dementia, and English only.
- This is a wellbeing aid, not a diagnosis.

## Tests

```
python -m pytest tests -q
```
