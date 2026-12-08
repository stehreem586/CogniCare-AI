"""Multimodal fusion (Module 2, FE-4).

Late fusion with three weights per modality:
  prior      - how accurate the modality's model is in general (settings);
  confidence - how certain the model is about this input (1 - entropy);
  quality    - how usable this input is (lighting, length, loudness...).

Each state is fused only over the modalities that can observe it (the voice
model has no "anxious" or "confused" class), then the result is renormalised.
The Flutter app has an identical implementation for offline use
(lib/features/emotion_analysis/services/emotion_fusion.dart).
"""

from __future__ import annotations

from typing import Dict, Iterable, List

from .config import settings
from .labels import MODALITY_COVERAGE, STATES, normalize, top_state
from .result import ModalityResult

MIN_WEIGHT = 0.05


def prior(modality: str) -> float:
    return {
        "text": settings.weight_text,
        "face": settings.weight_face,
        "voice": settings.weight_voice,
    }.get(modality, 0.5)


def modality_weight(result: ModalityResult) -> float:
    # Confidence is floored so an uncertain modality still counts a little.
    return prior(result.modality) * result.quality * (0.25 + 0.75 * result.confidence)


def fuse(results: Iterable[ModalityResult]) -> Dict[str, object]:
    usable: List[ModalityResult] = [r for r in results if r.available and r.distribution]
    if not usable:
        return {"available": False, "reason": "No usable input. Add text, a photo or a voice note."}

    weights = {r.modality: max(MIN_WEIGHT, modality_weight(r)) for r in usable}
    fused: Dict[str, float] = {}
    for state in STATES:
        num = den = 0.0
        for r in usable:
            if state in MODALITY_COVERAGE.get(r.modality, frozenset(STATES)):
                num += weights[r.modality] * r.distribution.get(state, 0.0)
                den += weights[r.modality]
        fused[state] = num / den if den else 0.0
    fused = normalize(fused)
    state, probability = top_state(fused)

    agreeing = [r.modality for r in usable if r.state == state]
    agreement = len(agreeing) / len(usable)
    total_w = sum(weights.values())
    return {
        "available": True,
        "state": state,
        "probability": round(probability, 4),
        # Final confidence: the top probability, discounted when the
        # modalities disagree with each other.
        "confidence": round(probability * (0.8 + 0.2 * agreement), 4),
        "agreement": round(agreement, 3),
        "distribution": {k: round(v, 4) for k, v in fused.items()},
        "weights": {k: round(v / total_w, 4) for k, v in weights.items()},
        "modalitiesUsed": [r.modality for r in usable],
    }
