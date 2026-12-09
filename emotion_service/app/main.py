"""CogniCare AI - Module 2 emotion analysis API.

Run:  uvicorn app.main:app --host 0.0.0.0 --port 8000
Docs: http://localhost:8000/docs
"""

from __future__ import annotations

import time
from contextlib import asynccontextmanager
from typing import List, Optional

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from . import face_model, text_model, voice_model
from .config import MODEL_VERSION, settings
from .fusion import fuse
from .labels import STATES, VALENCE
from .result import ModalityResult, unavailable

_loaded: set[str] = set()


@asynccontextmanager
async def lifespan(_app: FastAPI):
    if settings.preload_models:
        text_model.load(); _loaded.add("text")
        face_model.load(); _loaded.add("face")
        voice_model.load(); _loaded.add("voice")
    yield


app = FastAPI(
    title="CogniCare AI - Emotion Detection & Mental State Analysis",
    version=MODEL_VERSION,
    description="Module 2: text, facial and voice emotion analysis with multimodal fusion.",
    lifespan=lifespan,
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in settings.cors_origins.split(",")],
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)


def require_key(x_api_key: Optional[str] = Header(default=None)) -> None:
    if settings.api_key and x_api_key != settings.api_key:
        raise HTTPException(status_code=401, detail="Invalid API key.")


async def _read_upload(upload: Optional[UploadFile]) -> bytes:
    if upload is None:
        return b""
    data = await upload.read()
    if len(data) > settings.max_upload_mb * 1024 * 1024:
        raise HTTPException(status_code=413, detail="File is too large.")
    return data


def _mark(name: str) -> None:
    _loaded.add(name)


@app.get("/health")
def health():
    return {
        "status": "ok",
        "modelVersion": MODEL_VERSION,
        "states": list(STATES),
        "loaded": sorted(_loaded),
        "models": {
            "text": [settings.text_model, settings.text_aux_model],
            "face": face_model.ensemble(),
            "voice": settings.voice_model,
            "asr": settings.asr_model if settings.enable_asr else None,
        },
    }


class TextRequest(BaseModel):
    text: str = Field(..., max_length=5000)


def _response(fused: dict, modalities: list[ModalityResult], started: float, transcript=None):
    return {
        "modelVersion": MODEL_VERSION,
        "result": fused,
        "valence": VALENCE.get(fused.get("state"), 0.0) if fused.get("available") else None,
        "modalities": {m.modality: m.to_json() for m in modalities},
        "transcript": transcript,
        "latencyMs": int((time.perf_counter() - started) * 1000),
    }


@app.post("/analyze/text", dependencies=[Depends(require_key)])
async def analyze_text(body: TextRequest):
    started = time.perf_counter()
    result = await run_in_threadpool(text_model.analyze_text, body.text)
    _mark("text")
    return _response(fuse([result]), [result], started)


@app.post("/analyze/face", dependencies=[Depends(require_key)])
async def analyze_face(image: UploadFile = File(...)):
    started = time.perf_counter()
    data = await _read_upload(image)
    result = await run_in_threadpool(face_model.analyze_face, data)
    _mark("face")
    return _response(fuse([result]), [result], started)


@app.post("/analyze/face/live", dependencies=[Depends(require_key)])
async def analyze_face_live(image: UploadFile = File(...)):
    """One live camera frame: a fast, compact answer for the camera preview.

    The app calls this a few times a second while the camera is open, shows
    the (smoothed) expression on screen, and keeps the best frames for the
    check-in itself (/analyze/multimodal with several `image` parts).
    """
    started = time.perf_counter()
    data = await _read_upload(image)
    result = await run_in_threadpool(face_model.analyze_face, data)
    _mark("face")
    return {
        "modelVersion": MODEL_VERSION,
        "face": result.to_json(),
        "latencyMs": int((time.perf_counter() - started) * 1000),
    }


@app.post("/analyze/voice", dependencies=[Depends(require_key)])
async def analyze_voice(audio: UploadFile = File(...)):
    started = time.perf_counter()
    data = await _read_upload(audio)
    tone, transcript = await run_in_threadpool(voice_model.analyze_voice, data)
    _mark("voice")
    modalities = [tone]
    if transcript:
        modalities.append(await run_in_threadpool(text_model.analyze_text, transcript))
    return _response(fuse(modalities), modalities, started, transcript)


@app.post("/analyze/multimodal", dependencies=[Depends(require_key)])
async def analyze_multimodal(
    text: Optional[str] = Form(default=None, max_length=5000),
    image: Optional[List[UploadFile]] = File(default=None),
    audio: Optional[UploadFile] = File(default=None),
):
    """FE-4: analyse any combination of text, face and a voice note.

    `image` may be repeated: the live camera sends its best frames of the
    last few seconds, which are analysed and combined into one face result.
    """
    started = time.perf_counter()
    frames = [b for b in [await _read_upload(u) for u in (image or [])] if b]
    audio_bytes = await _read_upload(audio)

    modalities: list[ModalityResult] = []
    transcript = None
    if audio_bytes:
        tone, transcript = await run_in_threadpool(voice_model.analyze_voice, audio_bytes)
        modalities.append(tone)
        _mark("voice")
    if frames:
        modalities.append(await run_in_threadpool(face_model.analyze_frames, frames))
        _mark("face")

    # Spoken words join the typed words in the text modality, so the language
    # signal is counted once and the voice modality stays purely about tone.
    combined = " ".join(p.strip() for p in (text or "", transcript or "") if p and p.strip())
    if combined:
        modalities.append(await run_in_threadpool(text_model.analyze_text, combined))
        _mark("text")
    elif text is not None:
        modalities.append(unavailable("text", "No text was provided."))

    if not modalities:
        raise HTTPException(status_code=400, detail="Send text, an image or an audio file.")
    return _response(fuse(modalities), modalities, started, transcript)
