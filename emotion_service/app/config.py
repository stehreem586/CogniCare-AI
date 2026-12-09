"""Runtime settings, read from environment variables."""

from __future__ import annotations

import os
from dataclasses import dataclass


def _flag(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    # Text (FE-1). The primary model is the most accurate general English
    # emotion classifier on Hugging Face; the auxiliary GoEmotions model adds
    # "confusion" and "nervousness" classes that matter for dementia.
    text_model: str = os.getenv("TEXT_MODEL", "j-hartmann/emotion-english-distilroberta-base")
    text_aux_model: str = os.getenv("TEXT_AUX_MODEL", "SamLowe/roberta-base-go_emotions")
    # Chosen on the dev split of evaluation/data/dementia_text_benchmark.csv.
    text_aux_weight: float = float(os.getenv("TEXT_AUX_WEIGHT", "0.65"))

    # Face (FE-1). Expression model(s), "name:weight,..." with names from
    # face_model.CANDIDATES. HSEmotion EfficientNet-B0 (AffectNet) was the
    # most accurate single model on real-world faces (RAF-DB) and is ~7x
    # faster than the ViTs, which matters for the live camera; adding models
    # gave no reliable gain (evaluation/README.md).
    face_ensemble: str = os.getenv("FACE_ENSEMBLE", "hse-b0-mtl:1")
    # Live check-ins send a burst of camera frames; at most this many are used.
    max_face_frames: int = int(os.getenv("MAX_FACE_FRAMES", "8"))

    # Voice (FE-2). HuBERT-large is the frozen encoder for tone (a classifier
    # trained on top lives in models/voice_head.joblib); Whisper transcribes
    # the words, which are then scored by the text model.
    voice_model: str = os.getenv("VOICE_MODEL", "superb/hubert-large-superb-er")
    asr_model: str = os.getenv("ASR_MODEL", "openai/whisper-base.en")
    enable_asr: bool = _flag("ENABLE_ASR", True)

    # Fusion (FE-4): prior reliability of each modality. These follow the
    # measured accuracy of each model (see evaluation/README.md).
    weight_text: float = float(os.getenv("WEIGHT_TEXT", "1.0"))
    weight_face: float = float(os.getenv("WEIGHT_FACE", "0.85"))
    weight_voice: float = float(os.getenv("WEIGHT_VOICE", "0.6"))

    preload_models: bool = _flag("PRELOAD_MODELS", False)
    api_key: str = os.getenv("EMOTION_API_KEY", "")
    max_upload_mb: float = float(os.getenv("MAX_UPLOAD_MB", "8"))
    max_audio_seconds: float = float(os.getenv("MAX_AUDIO_SECONDS", "30"))
    cors_origins: str = os.getenv("CORS_ORIGINS", "*")


settings = Settings()

MODEL_VERSION = "m2-2026.12"


import threading
from typing import Callable, TypeVar

_T = TypeVar("_T")
_LOAD_LOCK = threading.RLock()


def cached_loader(fn: Callable[[], _T]) -> Callable[[], _T]:
    """Load a model once, even when several requests arrive together.

    Importing transformers from two threads at once can fail with a partially
    initialised module, so the first load is serialised behind one lock.
    """
    sentinel = object()
    value: list = [sentinel]

    def wrapper() -> _T:
        if value[0] is sentinel:
            with _LOAD_LOCK:
                if value[0] is sentinel:
                    value[0] = fn()
        return value[0]

    wrapper.__name__ = fn.__name__
    return wrapper
