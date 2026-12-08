"""Text emotion analysis (Module 2, FE-1: NLP-based sentiment analysis)."""

from __future__ import annotations

import re

from typing import Dict

from .config import cached_loader, settings
from .confusion import apply_cues, detect_cues
from .labels import EKMAN_MAP, GO_EMOTIONS_MAP, map_scores, normalize
from .result import ModalityResult, unavailable

_WORD = re.compile(r"[A-Za-z']+")


@cached_loader
def _primary():
    from transformers import pipeline

    return pipeline("text-classification", model=settings.text_model, top_k=None, truncation=True)


@cached_loader
def _auxiliary():
    if not settings.text_aux_model or settings.text_aux_weight <= 0:
        return None
    from transformers import pipeline

    return pipeline("text-classification", model=settings.text_aux_model, top_k=None, truncation=True)


def load() -> None:
    _primary()
    _auxiliary()


def _scores(classifier, text: str):
    out = classifier(text)
    # A single string returns [[{label, score}, ...]] with top_k=None.
    if out and isinstance(out[0], list):
        out = out[0]
    return out


def _sentences(text: str) -> list[str]:
    parts = [p.strip() for p in re.split(r"(?<=[.!?])\s+|\n+", text) if p.strip()]
    return parts or [text]


def model_distribution(text: str) -> Dict[str, float]:
    """Ensemble distribution from the transformer models only (no cues)."""
    primary = map_scores(_scores(_primary(), text), EKMAN_MAP)
    aux_model = _auxiliary()
    if aux_model is None:
        return primary
    aux_raw = _scores(aux_model, text)
    # GoEmotions is multi-label (sigmoid outputs); map_scores renormalises.
    aux = map_scores(aux_raw, GO_EMOTIONS_MAP)
    w = settings.text_aux_weight
    return normalize({k: (1 - w) * primary[k] + w * aux[k] for k in primary})


def analyze_text(text: str) -> ModalityResult:
    text = (text or "").strip()
    if not text:
        return unavailable("text", "No text was provided.")
    words = _WORD.findall(text)
    if not words:
        return unavailable("text", "The text has no words to analyse.")

    # Long entries are scored sentence by sentence and averaged, with the
    # last sentences weighted a little more: how someone ends a message is
    # usually closest to how they feel now.
    sentences = _sentences(text)[-8:]
    if len(sentences) == 1:
        dist = model_distribution(text)
    else:
        total = {}
        weight_sum = 0.0
        for i, sentence in enumerate(sentences):
            w = 1.0 + 0.5 * (i / max(1, len(sentences) - 1))
            d = model_distribution(sentence)
            for k, v in d.items():
                total[k] = total.get(k, 0.0) + w * v
            weight_sum += w
        dist = {k: v / weight_sum for k, v in total.items()}

    cues = detect_cues(text)
    dist = apply_cues(dist, cues)

    # One or two words ("fine", "ok") carry little signal.
    quality = min(1.0, 0.45 + 0.11 * len(words))
    return ModalityResult(
        modality="text",
        available=True,
        distribution=normalize(dist),
        quality=quality,
        details={"cues": cues.as_dict(), "words": len(words)},
    )
