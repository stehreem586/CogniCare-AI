"""Facial expression analysis (Module 2, FE-1: facial emotion).

Used for live camera check-ins: the app streams frames from the front
camera, each frame is analysed here, and the final check-in combines the
best frames of the last few seconds.

Per-frame pipeline
  1. fix phone orientation (EXIF), bound the size;
  2. find the face with YuNet, a small CNN face detector (far more reliable
     than Haar cascades on real camera frames: angles, glasses, poor light),
     falling back to Haar cascades if the YuNet file is missing; if no face
     is found the frame is also tried rotated by 90 degrees;
  3. align the face so the eyes are level (rotation from the eye landmarks),
     then crop it the way each model was trained;
  4. estimate head turn and image quality (light, contrast, blur, size); a
     turned or poor face gets less weight, a missing face is rejected rather
     than guessed;
  5. classify with an ensemble of expression models (chosen and weighted on
     a held-out benchmark, see evaluation/README.md) and map the classes onto
     the six app states.

Several frames are combined by a weighted average (quality x certainty), so
a blink, a mid-word mouth shape or a motion-blurred frame cannot decide the
result on its own.
"""

from __future__ import annotations

import hashlib
import io
import math
import threading
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np
from PIL import Image, ImageOps

from .config import cached_loader, settings
from .labels import EKMAN_MAP, STATES, map_scores, normalize, top_state
from .result import ModalityResult, unavailable

MODELS_DIR = Path(__file__).resolve().parent.parent / "models"
YUNET_FILE = MODELS_DIR / "face_detection_yunet_2023mar.onnx"

_HSE_URL = "https://github.com/av-savchenko/face-emotion-recognition/raw/main/models/affectnet_emotions/onnx/"
_HSE_LABELS = ["anger", "contempt", "disgust", "fear", "happiness", "neutral", "sadness", "surprise"]

# Expression models that can be used in the ensemble. "hf" models run with a
# transformers pipeline; "onnx" models (HSEmotion, EfficientNet trained on
# AffectNet, Apache-2.0) run with OpenCV's DNN module and are downloaded on
# first use and checked against a SHA-256.
CANDIDATES: Dict[str, dict] = {
    # ViT trained on FER2013 (grayscale 48x48 faces).
    "vit-fer2013": {"kind": "hf", "id": "trpakov/vit-face-expression", "gray": True, "margin": 0.18},
    # ViT trained on FER2013 + MMI + AffectNet.
    "vit-fer-affectnet": {"kind": "hf", "id": "mo-thecreator/vit-Facial-Expression-Recognition",
                          "gray": False, "margin": 0.18},
    "vit-dima806": {"kind": "hf", "id": "dima806/facial_emotions_image_detection", "gray": False,
                    "margin": 0.18},
    # HSEmotion EfficientNet-B0, AffectNet then fine-tuned on AFEW (video frames).
    "hse-b0-afew": {"kind": "onnx", "file": "enet_b0_8_best_afew.onnx", "size": 224, "extra": 0,
                    "sha256": "7aa2ea31c1311f4f8aa9d3fdb085d418dd4e7a48c4b9ed41df8c044f91d0213f",
                    "margin": 0.0},
    # HSEmotion EfficientNet-B2, AffectNet 8 classes.
    "hse-b2": {"kind": "onnx", "file": "enet_b2_8.onnx", "size": 260, "extra": 0,
               "sha256": "180a9d4845b59393de4511598a0d1d34b705034691ea32959ce5009db7cf52b7",
               "margin": 0.0},
    # HSEmotion EfficientNet-B0 multi-task (emotion + valence/arousal).
    "hse-b0-mtl": {"kind": "onnx", "file": "enet_b0_8_va_mtl.onnx", "size": 224, "extra": 2,
                   "sha256": "c43e056ad388d4a8dc911832b8291435b2af537f967e5870ebd731574ec7e812",
                   "margin": 0.0},
}

SEVEN = ["angry", "disgust", "fear", "happy", "sad", "surprise", "neutral"]
_ALIAS = {"anger": "angry", "happiness": "happy", "joy": "happy", "sadness": "sad",
          "contempt": "disgust"}

_LOCK = threading.RLock()  # OpenCV detectors and DNN nets are not thread-safe


def ensemble() -> Dict[str, float]:
    """Parse FACE_ENSEMBLE ("name:weight,name:weight")."""
    out: Dict[str, float] = {}
    for part in settings.face_ensemble.split(","):
        if not part.strip():
            continue
        name, _, weight = part.partition(":")
        name = name.strip()
        if name not in CANDIDATES:
            raise ValueError(f"Unknown face model '{name}'. Choose from {sorted(CANDIDATES)}.")
        out[name] = float(weight) if weight else 1.0
    if not out:
        raise ValueError("FACE_ENSEMBLE is empty.")
    return out


# ------------------------------------------------------------------ models

_hf_cache: Dict[str, object] = {}
_onnx_cache: Dict[str, object] = {}


def _ensure_file(path: Path, url: str, sha256: str) -> Path:
    if path.exists() and _sha256(path) == sha256:
        return path
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".part")
    urllib.request.urlretrieve(url, tmp)  # noqa: S310 - fixed https URL
    if _sha256(tmp) != sha256:
        tmp.unlink(missing_ok=True)
        raise RuntimeError(f"Checksum mismatch for {path.name}; not using it.")
    tmp.replace(path)
    return path


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _model(name: str):
    spec = CANDIDATES[name]
    with _LOCK:
        if spec["kind"] == "hf":
            if name not in _hf_cache:
                from transformers import pipeline

                _hf_cache[name] = pipeline("image-classification", model=spec["id"], top_k=None)
            return _hf_cache[name]
        if name not in _onnx_cache:
            import cv2

            path = _ensure_file(MODELS_DIR / spec["file"], _HSE_URL + spec["file"], spec["sha256"])
            _onnx_cache[name] = cv2.dnn.readNetFromONNX(str(path))
        return _onnx_cache[name]


def seven_class(raw: Dict[str, float]) -> np.ndarray:
    """Collapse a model's own labels onto the 7 basic expressions."""
    out = np.zeros(len(SEVEN))
    for label, p in raw.items():
        name = _ALIAS.get(str(label).lower(), str(label).lower())
        if name in SEVEN:
            out[SEVEN.index(name)] += float(p)
    total = out.sum()
    return out / total if total > 0 else np.full(len(SEVEN), 1 / len(SEVEN))


def raw_scores(name: str, face_rgb: np.ndarray) -> Dict[str, float]:
    """Run one model on an already-cropped RGB face; returns label -> prob."""
    spec = CANDIDATES[name]
    model = _model(name)
    if spec["kind"] == "hf":
        img = Image.fromarray(face_rgb)
        img = (img.convert("L") if spec["gray"] else img).convert("RGB").resize((224, 224))
        with _LOCK:
            out = model(img)
        return {o["label"]: float(o["score"]) for o in out}

    import cv2

    size = spec["size"]
    x = cv2.resize(face_rgb, (size, size)).astype(np.float32) / 255.0
    x = (x - np.array([0.485, 0.456, 0.406], np.float32)) / np.array([0.229, 0.224, 0.225], np.float32)
    blob = x.transpose(2, 0, 1)[np.newaxis].copy()
    with _LOCK:
        model.setInput(blob)
        logits = model.forward()[0]
    if spec["extra"]:
        logits = logits[: -spec["extra"]]
    e = np.exp(logits - logits.max())
    probs = e / e.sum()
    return dict(zip(_HSE_LABELS, probs.tolist()))


def classify_face(face_crops: Dict[float, np.ndarray]) -> np.ndarray:
    """Ensemble 7-class probabilities. face_crops maps margin -> RGB crop."""
    total = np.zeros(len(SEVEN))
    weight_sum = 0.0
    for name, weight in ensemble().items():
        crop = face_crops[CANDIDATES[name]["margin"]]
        total += weight * seven_class(raw_scores(name, crop))
        weight_sum += weight
    return total / weight_sum


# ------------------------------------------------------------------ detection

@dataclass
class Face:
    box: Tuple[float, float, float, float]  # x, y, w, h in pixels
    right_eye: Optional[Tuple[float, float]] = None  # the person's right eye (image left)
    left_eye: Optional[Tuple[float, float]] = None
    nose: Optional[Tuple[float, float]] = None
    score: float = 1.0


@cached_loader
def _yunet():
    import cv2

    if not YUNET_FILE.exists():
        return None
    return cv2.FaceDetectorYN.create(str(YUNET_FILE), "", (320, 320), 0.6, 0.3, 50)


@cached_loader
def _haar():
    import cv2

    base = cv2.data.haarcascades
    return (
        cv2.CascadeClassifier(base + "haarcascade_frontalface_default.xml"),
        cv2.CascadeClassifier(base + "haarcascade_frontalface_alt2.xml"),
    )


def detect_face(rgb: np.ndarray) -> Optional[Face]:
    """Largest face in the image (the patient is closest to the camera)."""
    import cv2

    h, w = rgb.shape[:2]
    det = _yunet()
    if det is not None:
        with _LOCK:
            det.setInputSize((w, h))
            _, faces = det.detect(np.ascontiguousarray(rgb[..., ::-1]))
        if faces is not None and len(faces):
            f = max(faces, key=lambda r: r[2] * r[3])
            return Face(
                box=(float(f[0]), float(f[1]), float(f[2]), float(f[3])),
                right_eye=(float(f[4]), float(f[5])),
                left_eye=(float(f[6]), float(f[7])),
                nose=(float(f[8]), float(f[9])),
                score=float(f[14]),
            )
        return None

    gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)
    min_side = max(40, int(min(h, w) * 0.12))
    for cascade in _haar():
        faces = cascade.detectMultiScale(gray, scaleFactor=1.1, minNeighbors=5,
                                         minSize=(min_side, min_side))
        if len(faces):
            x, y, fw, fh = max(faces, key=lambda f: f[2] * f[3])
            return Face(box=(float(x), float(y), float(fw), float(fh)), score=0.8)
    return None


def align_and_crop(rgb: np.ndarray, face: Face, margins: Sequence[float]) -> Dict[float, np.ndarray]:
    """Rotate so the eyes are level, then cut a square crop per margin."""
    import cv2

    x, y, fw, fh = face.box
    cx, cy = x + fw / 2, y + fh / 2
    image = rgb
    if face.right_eye and face.left_eye:
        (rx, ry), (lx, ly) = face.right_eye, face.left_eye
        angle = math.degrees(math.atan2(ly - ry, lx - rx))
        if abs(angle) > 2:
            m = cv2.getRotationMatrix2D(((rx + lx) / 2, (ry + ly) / 2), angle, 1.0)
            image = cv2.warpAffine(rgb, m, (rgb.shape[1], rgb.shape[0]),
                                   flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
            cx, cy = (m @ np.array([cx, cy, 1.0])).tolist()

    side = max(fw, fh)
    crops: Dict[float, np.ndarray] = {}
    for margin in margins:
        half = side * (1 + 2 * margin) / 2
        x0, y0 = int(round(cx - half)), int(round(cy - half))
        x1, y1 = int(round(cx + half)), int(round(cy + half))
        # Pad instead of clipping so the face stays centred near the edges.
        pad = max(0, -x0, -y0, x1 - image.shape[1], y1 - image.shape[0])
        src = cv2.copyMakeBorder(image, pad, pad, pad, pad, cv2.BORDER_REPLICATE) if pad else image
        crops[margin] = np.ascontiguousarray(src[y0 + pad : y1 + pad, x0 + pad : x1 + pad])
    return crops


def head_turn(face: Face) -> float:
    """How far the head is turned sideways: 0 = facing the camera, ~1 = profile."""
    if not (face.right_eye and face.left_eye and face.nose):
        return 0.0
    (rx, ry), (lx, ly), (nx, _) = face.right_eye, face.left_eye, face.nose
    eye_dist = math.hypot(lx - rx, ly - ry)
    if eye_dist < 1:
        return 1.0
    return min(1.0, abs(nx - (rx + lx) / 2) / eye_dist * 2)


def frame_quality(face_rgb: np.ndarray, face: Face) -> Tuple[float, List[str]]:
    import cv2

    gray = cv2.cvtColor(face_rgb, cv2.COLOR_RGB2GRAY)
    notes: List[str] = []
    q = 1.0
    brightness = float(gray.mean())
    if brightness < 55:
        q *= 0.5
        notes.append("The face is in the dark. More light would help.")
    elif brightness > 210:
        q *= 0.6
        notes.append("Too much light on the face.")
    if float(gray.std()) < 25:
        q *= 0.75
        notes.append("Low contrast on the face.")
    side = min(face.box[2], face.box[3])
    if side < 64:
        q *= 0.6
        notes.append("Please come a little closer to the camera.")
    sharpness = float(cv2.Laplacian(cv2.resize(gray, (128, 128)), cv2.CV_64F).var())
    if sharpness < 40:
        q *= 0.7
        notes.append("The picture is blurry. Please hold still.")
    turn = head_turn(face)
    if turn > 0.5:
        q *= 0.45
        notes.append("Please look straight at the camera.")
    elif turn > 0.3:
        q *= 0.8
    q *= 0.6 + 0.4 * min(1.0, face.score)
    return q, notes


# ------------------------------------------------------------------ public API

def load() -> None:
    _yunet()
    _haar()
    for name in ensemble():
        _model(name)


def _decode(image_bytes: bytes) -> Optional[np.ndarray]:
    try:
        image = Image.open(io.BytesIO(image_bytes))
        image = ImageOps.exif_transpose(image).convert("RGB")
    except Exception:
        return None
    image.thumbnail((960, 960))
    return np.asarray(image)


def analyze_face(image_bytes: bytes) -> ModalityResult:
    """Analyse one photo or camera frame."""
    if not image_bytes:
        return unavailable("face", "No camera picture was received.")
    rgb = _decode(image_bytes)
    if rgb is None:
        return unavailable("face", "The camera picture could not be read.")

    face, rotation = None, 0
    for k in (0, 1, 3):  # upright, then rotated 90 degrees either way
        candidate = np.ascontiguousarray(np.rot90(rgb, k)) if k else rgb
        face = detect_face(candidate)
        if face is not None:
            rgb, rotation = candidate, k * 90
            break
    if face is None:
        return unavailable(
            "face", "No face was found. Please look at the camera in good light."
        )

    margins = sorted({CANDIDATES[n]["margin"] for n in ensemble()} | {0.0})
    crops = align_and_crop(rgb, face, margins)
    quality, notes = frame_quality(crops[0.0], face)
    p7 = classify_face(crops)
    dist = normalize(map_scores(dict(zip(SEVEN, p7.tolist())), EKMAN_MAP))

    h, w = rgb.shape[:2]
    x, y, fw, fh = face.box
    return ModalityResult(
        modality="face",
        available=True,
        distribution=dist,
        quality=round(quality, 3),
        details={
            # Normalised to the analysed image, so the app can draw it on the preview.
            "faceBox": [round(x / w, 4), round(y / h, 4), round(fw / w, 4), round(fh / h, 4)],
            "rotation": rotation,
            "headTurn": round(head_turn(face), 3),
            "expressions": {k: round(v, 4) for k, v in zip(SEVEN, p7.tolist())},
            "notes": notes,
        },
    )


def combine_frames(frames: Sequence[ModalityResult]) -> ModalityResult:
    """Merge several analysed frames of the same check-in into one result.

    Each usable frame is weighted by quality x certainty; frames with no face
    are ignored. The combined quality is the mean of the usable frames, with a
    small bonus for having several (agreeing frames are more trustworthy).
    """
    usable = [f for f in frames if f.available and f.distribution]
    if not usable:
        reason = next((f.reason for f in frames if f.reason), "No face was found.")
        return unavailable("face", reason)
    if len(usable) == 1 and len(frames) == 1:
        return usable[0]

    weights = [max(0.02, f.quality * (0.25 + 0.75 * f.confidence)) for f in usable]
    merged = {s: sum(w * f.distribution.get(s, 0.0) for w, f in zip(weights, usable)) / sum(weights)
              for s in STATES}
    merged = normalize(merged)
    state = top_state(merged)[0]
    agreeing = sum(1 for f in usable if f.state == state) / len(usable)
    base_quality = sum(f.quality for f in usable) / len(usable)
    quality = min(1.0, base_quality * (1 + 0.1 * min(len(usable) - 1, 3)))

    notes: List[str] = []
    for f in usable:
        for note in f.details.get("notes", []):
            if note not in notes:
                notes.append(note)
    return ModalityResult(
        modality="face",
        available=True,
        distribution=merged,
        quality=round(quality, 3),
        details={
            "framesUsed": len(usable),
            "framesTotal": len(frames),
            "frameAgreement": round(agreeing, 3),
            "frameStates": [f.state for f in usable],
            "notes": notes[:3],
        },
    )


def analyze_frames(frames: Sequence[bytes]) -> ModalityResult:
    """Analyse a burst of camera frames and combine them."""
    frames = [f for f in frames if f][: settings.max_face_frames]
    if not frames:
        return unavailable("face", "No camera picture was received.")
    return combine_frames([analyze_face(f) for f in frames])
