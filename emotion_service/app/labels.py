"""Emotional states used by CogniCare AI and the mappings from each model's
raw labels onto them.

Module 2 (FE-3) classifies a patient into one of six states. The first three
(calm, happy, sad) are named in the proposal; angry, anxious (stress) and
confused come from the scope section and matter most for dementia care.

Every model speaks its own label set, so each raw label is spread over the
app states with a weight row that sums to 1. Keeping this in one place means
the face, voice and text models always agree on what a state means.
"""

from __future__ import annotations

from typing import Dict, Iterable, Mapping

STATES: tuple[str, ...] = ("happy", "calm", "sad", "angry", "anxious", "confused")

# Valence used for trend charts and the well-being score (-1 .. 1).
VALENCE: Dict[str, float] = {
    "happy": 1.0,
    "calm": 0.6,
    "confused": -0.3,
    "anxious": -0.6,
    "sad": -0.8,
    "angry": -0.9,
}

# Ekman-style 7 labels (FER2013 face models and j-hartmann text model).
EKMAN_MAP: Dict[str, Dict[str, float]] = {
    "anger": {"angry": 1.0},
    "angry": {"angry": 1.0},
    "disgust": {"angry": 0.7, "sad": 0.3},
    "fear": {"anxious": 1.0},
    "joy": {"happy": 1.0},
    "happy": {"happy": 1.0},
    "happiness": {"happy": 1.0},
    "neutral": {"calm": 1.0},
    "sadness": {"sad": 1.0},
    "sad": {"sad": 1.0},
    # Surprise without positive context is, for people with dementia, most
    # often bewilderment; part of it stays with happy for pleasant surprises.
    "surprise": {"confused": 0.5, "happy": 0.3, "anxious": 0.2},
    "contempt": {"angry": 1.0},
}

# GoEmotions 28 labels (SamLowe/roberta-base-go_emotions).
GO_EMOTIONS_MAP: Dict[str, Dict[str, float]] = {
    "admiration": {"happy": 1.0},
    "amusement": {"happy": 1.0},
    "anger": {"angry": 1.0},
    "annoyance": {"angry": 1.0},
    "approval": {"happy": 0.6, "calm": 0.4},
    "caring": {"happy": 0.6, "calm": 0.4},
    "confusion": {"confused": 1.0},
    "curiosity": {"confused": 0.4, "calm": 0.6},
    "desire": {"happy": 0.7, "calm": 0.3},
    "disappointment": {"sad": 1.0},
    "disapproval": {"angry": 0.7, "sad": 0.3},
    "disgust": {"angry": 0.8, "sad": 0.2},
    "embarrassment": {"anxious": 0.6, "sad": 0.4},
    "excitement": {"happy": 1.0},
    "fear": {"anxious": 1.0},
    "gratitude": {"happy": 1.0},
    "grief": {"sad": 1.0},
    "joy": {"happy": 1.0},
    "love": {"happy": 1.0},
    "nervousness": {"anxious": 1.0},
    "optimism": {"happy": 1.0},
    "pride": {"happy": 1.0},
    "realization": {"calm": 0.6, "confused": 0.4},
    "relief": {"calm": 0.7, "happy": 0.3},
    "remorse": {"sad": 1.0},
    "sadness": {"sad": 1.0},
    "surprise": {"confused": 0.5, "happy": 0.3, "anxious": 0.2},
    "neutral": {"calm": 1.0},
}

# IEMOCAP 4-class speech emotion labels (superb/*-superb-er models) and the
# RAVDESS-style labels some alternative speech models use.
SPEECH_MAP: Dict[str, Dict[str, float]] = {
    "neu": {"calm": 1.0},
    "hap": {"happy": 1.0},
    "ang": {"angry": 1.0},
    "sad": {"sad": 1.0},
    "neutral": {"calm": 1.0},
    "calm": {"calm": 1.0},
    "happy": {"happy": 1.0},
    "angry": {"angry": 1.0},
    "fearful": {"anxious": 1.0},
    "fear": {"anxious": 1.0},
    "disgust": {"angry": 0.7, "sad": 0.3},
    "surprised": {"confused": 0.5, "happy": 0.3, "anxious": 0.2},
    "surprise": {"confused": 0.5, "happy": 0.3, "anxious": 0.2},
}

# States each modality can actually observe. Fusion only lets a modality vote
# on states it can see, so a voice model that has no "confused" class does not
# drag the confused probability towards zero.
MODALITY_COVERAGE: Dict[str, frozenset[str]] = {
    "text": frozenset(STATES),
    "face": frozenset(STATES),
    "voice": frozenset({"happy", "calm", "sad", "angry", "anxious"}),
}


def empty_distribution() -> Dict[str, float]:
    return {state: 0.0 for state in STATES}


def normalize(dist: Mapping[str, float]) -> Dict[str, float]:
    total = sum(max(0.0, float(v)) for v in dist.values())
    if total <= 0:
        return {state: 1.0 / len(STATES) for state in STATES}
    return {state: max(0.0, float(dist.get(state, 0.0))) / total for state in STATES}


def map_scores(
    raw_scores: Iterable[Mapping[str, float]] | Mapping[str, float],
    mapping: Mapping[str, Mapping[str, float]],
) -> Dict[str, float]:
    """Project raw model scores (label -> probability) onto the app states.

    Accepts either a dict or the list of {"label", "score"} dicts that a
    Hugging Face pipeline returns. Unknown labels are ignored.
    """
    if isinstance(raw_scores, Mapping):
        items = raw_scores.items()
    else:
        items = ((item["label"], item["score"]) for item in raw_scores)

    dist = empty_distribution()
    for label, score in items:
        row = mapping.get(str(label).strip().lower())
        if not row:
            continue
        for state, weight in row.items():
            dist[state] += float(score) * weight
    return normalize(dist)


def top_state(dist: Mapping[str, float]) -> tuple[str, float]:
    state = max(STATES, key=lambda s: dist.get(s, 0.0))
    return state, float(dist.get(state, 0.0))
