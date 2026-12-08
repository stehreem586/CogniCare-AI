"""Common result type returned by every modality analyser."""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Any, Dict, Optional

from .labels import STATES, top_state


@dataclass
class ModalityResult:
    modality: str
    available: bool
    distribution: Dict[str, float] = field(default_factory=dict)
    # 0..1 multiplier describing input quality (lighting, face size, audio
    # loudness, text length). Low-quality inputs get less say in fusion.
    quality: float = 1.0
    reason: Optional[str] = None
    details: Dict[str, Any] = field(default_factory=dict)

    @property
    def state(self) -> Optional[str]:
        if not self.available or not self.distribution:
            return None
        return top_state(self.distribution)[0]

    @property
    def confidence(self) -> float:
        """Model certainty: 1 - normalised entropy of the distribution."""
        if not self.available or not self.distribution:
            return 0.0
        probs = [max(1e-12, self.distribution.get(s, 0.0)) for s in STATES]
        entropy = -sum(p * math.log(p) for p in probs)
        return max(0.0, 1.0 - entropy / math.log(len(STATES)))

    @property
    def top_probability(self) -> float:
        if not self.available or not self.distribution:
            return 0.0
        return top_state(self.distribution)[1]

    def to_json(self) -> Dict[str, Any]:
        return {
            "modality": self.modality,
            "available": self.available,
            "state": self.state,
            "probability": round(self.top_probability, 4),
            "confidence": round(self.confidence, 4),
            "quality": round(self.quality, 3),
            "distribution": {k: round(v, 4) for k, v in self.distribution.items()},
            "reason": self.reason,
            "details": self.details,
        }


def unavailable(modality: str, reason: str) -> ModalityResult:
    return ModalityResult(modality=modality, available=False, reason=reason)
