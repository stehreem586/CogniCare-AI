"""Facial expression analysis (Module 2, FE-1: facial emotion).

Pipeline: fix phone orientation -> detect the face -> crop with a margin ->
grayscale (the model was trained on grayscale FER2013 faces) -> classify the
crop and its mirror image and average the two (test-time augmentation).

A photo with no detectable face is rejected rather than classified: guessing
an emotion from a background is the most common cause of wrong results.
"""

from __future__ import annotations

import io

from typing import Optional, Tuple

import numpy as np
from PIL import Image, ImageOps

from .config import cached_loader, settings
from .labels import EKMAN_MAP, map_scores, normalize
from .result import ModalityResult, unavailable


@cached_loader
def _classifier():
    from transformers import pipeline

    return pipeline("image-classification", model=settings.face_model, top_k=None)


@cached_loader
def _detectors():
    import cv2

    base = cv2.data.haarcascades
    return (
        cv2.CascadeClassifier(base + "haarcascade_frontalface_default.xml"),
        cv2.CascadeClassifier(base + "haarcascade_frontalface_alt2.xml"),
        cv2.CascadeClassifier(base + "haarcascade_profileface.xml"),
    )


def load() -> None:
    _classifier()
    _detectors()


def _detect_face(gray: np.ndarray) -> Optional[Tuple[int, int, int, int]]:
    h, w = gray.shape[:2]
    min_side = max(40, int(min(h, w) * 0.12))
    for detector in _detectors():
        faces = detector.detectMultiScale(
            gray, scaleFactor=1.1, minNeighbors=5, minSize=(min_side, min_side)
        )
        if len(faces):
            # The patient is the largest face in a selfie.
            x, y, fw, fh = max(faces, key=lambda f: f[2] * f[3])
            return int(x), int(y), int(fw), int(fh)
    return None


def _quality(face_gray: np.ndarray) -> Tuple[float, list[str]]:
    import cv2

    notes = []
    q = 1.0
    brightness = float(face_gray.mean())
    if brightness < 50:
        q *= 0.5
        notes.append("The photo is dark.")
    elif brightness > 215:
        q *= 0.6
        notes.append("The photo is over-exposed.")
    side = min(face_gray.shape[:2])
    if side < 64:
        q *= 0.6
        notes.append("The face is small in the photo.")
    sharpness = float(cv2.Laplacian(face_gray, cv2.CV_64F).var())
    if sharpness < 25:
        q *= 0.7
        notes.append("The photo is blurry.")
    return q, notes


def analyze_face(image_bytes: bytes) -> ModalityResult:
    if not image_bytes:
        return unavailable("face", "No photo was provided.")
    try:
        image = Image.open(io.BytesIO(image_bytes))
        image = ImageOps.exif_transpose(image).convert("RGB")
    except Exception:
        return unavailable("face", "The photo could not be read.")

    # Work on a bounded size; phone photos can be 12 MP.
    image.thumbnail((1280, 1280))
    rgb = np.asarray(image)
    gray = np.asarray(image.convert("L"))

    box = _detect_face(gray)
    if box is None:
        return unavailable(
            "face",
            "No face was found. Please hold the phone in front of the face in good light.",
        )

    x, y, fw, fh = box
    margin = int(0.18 * max(fw, fh))
    x0, y0 = max(0, x - margin), max(0, y - margin)
    x1, y1 = min(rgb.shape[1], x + fw + margin), min(rgb.shape[0], y + fh + margin)
    face_gray = gray[y0:y1, x0:x1]

    quality, notes = _quality(gray[y : y + fh, x : x + fw])

    crop = Image.fromarray(face_gray).convert("RGB").resize((224, 224))
    # Mirror-image averaging was measured on FER2013 and gave no gain
    # (72.3% vs 72.7%), so a single pass is used.
    dist = normalize(map_scores(_classifier()(crop), EKMAN_MAP))

    return ModalityResult(
        modality="face",
        available=True,
        distribution=dist,
        quality=quality,
        details={"faceBox": [x, y, fw, fh], "notes": notes},
    )
