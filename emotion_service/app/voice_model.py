"""Speech analysis (Module 2, FE-2: audio and speech tone).

Two things are taken from a voice recording:
  * tone  - HuBERT-large (frozen) turns the voice into an embedding, and a
            classifier trained speaker-independently on RAVDESS
            (evaluation/train_voice.py, models/voice_head.joblib) scores how
            something is said: calm, happy, sad, angry or anxious;
  * words - Whisper transcribes what is said, and the transcript is scored by
            the text model (FE-1). The multimodal endpoint merges the words
            into the text modality so they are not counted twice.
"""

from __future__ import annotations

import io
from pathlib import Path

from typing import Optional, Tuple

import numpy as np

from .config import cached_loader, settings
from .labels import normalize
from .result import ModalityResult, unavailable

SAMPLE_RATE = 16000
MAX_EMBED_SECONDS = 15.0
HEAD_PATH = Path(__file__).resolve().parents[1] / "models" / "voice_head.joblib"


@cached_loader
def _encoder():
    import torch
    from transformers import AutoFeatureExtractor, AutoModel

    extractor = AutoFeatureExtractor.from_pretrained(settings.voice_model)
    model = AutoModel.from_pretrained(settings.voice_model)
    model.eval()
    torch.set_grad_enabled(False)
    return extractor, model


@cached_loader
def _head():
    import joblib

    return joblib.load(HEAD_PATH)


def _tone_classifier():
    """Kept for compatibility: load everything the tone path needs."""
    return _encoder(), _head()


@cached_loader
def _asr():
    if not settings.enable_asr:
        return None
    from transformers import pipeline

    return pipeline("automatic-speech-recognition", model=settings.asr_model)


def load() -> None:
    _encoder()
    _head()
    _asr()


def decode_audio(data: bytes) -> Tuple[np.ndarray, int]:
    """Decode WAV/FLAC/OGG bytes to mono float32 at 16 kHz."""
    import soundfile as sf
    from scipy.signal import resample_poly

    audio, rate = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
    audio = audio.mean(axis=1)
    if rate != SAMPLE_RATE:
        from math import gcd

        g = gcd(int(rate), SAMPLE_RATE)
        audio = resample_poly(audio, SAMPLE_RATE // g, int(rate) // g).astype(np.float32)
    return audio, SAMPLE_RATE


def _trim_silence(audio: np.ndarray, threshold: float = 0.01) -> np.ndarray:
    frame = int(0.03 * SAMPLE_RATE)
    if len(audio) < frame:
        return audio
    n = len(audio) // frame
    energy = np.sqrt((audio[: n * frame].reshape(n, frame) ** 2).mean(axis=1))
    voiced = np.where(energy > threshold)[0]
    if voiced.size == 0:
        return audio[:0]
    return audio[voiced[0] * frame : (voiced[-1] + 1) * frame]


def prepare(audio: np.ndarray) -> np.ndarray:
    """Peak-normalise and trim leading/trailing silence."""
    peak = float(np.abs(audio).max()) if audio.size else 0.0
    if peak > 0:
        audio = audio / peak * 0.9
    return _trim_silence(audio)


def embed_layers(audio: np.ndarray) -> np.ndarray:
    """Mean-pooled hidden states of every encoder layer: (layers, dim)."""
    import torch

    extractor, model = _encoder()
    audio = audio[: int(MAX_EMBED_SECONDS * SAMPLE_RATE)]
    inputs = extractor(audio, sampling_rate=SAMPLE_RATE, return_tensors="pt")
    with torch.no_grad():
        out = model(**inputs, output_hidden_states=True)
    return torch.stack([h.mean(dim=1)[0] for h in out.hidden_states]).numpy()


def tone_distribution(voiced: np.ndarray) -> dict:
    head = _head()
    features = embed_layers(voiced)[head["layer"]][None, :]
    probs = head["classifier"].predict_proba(features)[0]
    return normalize({label: float(p) for label, p in zip(head["classes"], probs)})


def transcribe(audio: np.ndarray) -> Optional[str]:
    asr = _asr()
    if asr is None or len(audio) < SAMPLE_RATE // 2:
        return None
    out = asr({"raw": audio, "sampling_rate": SAMPLE_RATE})
    text = (out.get("text") or "").strip()
    return text or None


def analyze_voice(data: bytes, with_transcript: bool = True) -> Tuple[ModalityResult, Optional[str]]:
    if not data:
        return unavailable("voice", "No recording was provided."), None
    try:
        audio, _ = decode_audio(data)
    except Exception:
        return (
            unavailable("voice", "The recording could not be read. Please send a WAV file."),
            None,
        )

    audio = audio[: int(settings.max_audio_seconds * SAMPLE_RATE)]
    peak = float(np.abs(audio).max()) if audio.size else 0.0
    if peak < 0.005:
        return unavailable("voice", "The recording is silent."), None

    voiced = prepare(audio)
    seconds = len(voiced) / SAMPLE_RATE
    if seconds < 0.8:
        return unavailable("voice", "Please speak for a little longer."), None

    dist = tone_distribution(voiced)

    quality = min(1.0, 0.5 + 0.17 * seconds)  # ~3 s of speech for full weight
    if peak >= 0.999:
        quality *= 0.85  # clipped microphone

    transcript = transcribe(voiced) if with_transcript else None
    return (
        ModalityResult(
            modality="voice",
            available=True,
            distribution=dist,
            quality=quality,
            details={"speechSeconds": round(seconds, 2)},
        ),
        transcript,
    )
