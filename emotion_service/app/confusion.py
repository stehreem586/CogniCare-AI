"""Dementia-specific cue detector for text and transcripts.

General-purpose emotion models are trained on social-media text and almost
never output "confusion" for sentences such as "Where am I? Who are you?".
For people with dementia these disorientation phrases are the single most
important signal, so they are matched explicitly and blended into the text
distribution. Distress phrases (stress / worry) are handled the same way.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from typing import Dict, List

_CONFUSION_PATTERNS = [
    r"\bwhere am i\b",
    r"\bwhere (is|are) (my|the)\b",
    r"\bwhat (day|year|month|time) is it\b",
    r"\bwhat is (today|happening|going on)\b",
    r"\bwhat'?s (happening|going on)\b",
    r"\bwho are you\b",
    r"\bwho (is|was) (this|that|he|she)\b",
    r"\bi (do not|don'?t|can'?t|cannot) (remember|recall|recognise|recognize)\b",
    r"\bi (do not|don'?t) know (where|what|who|how)\b",
    r"\bi (do not|don'?t) understand\b",
    r"\bi forg[oe]t\b",
    r"\bi'?ve forgotten\b",
    r"\b(i'?m|i am|feel|feeling) (so |very |a bit |really )?(lost|confused|muddled|mixed up)\b",
    r"\bcan'?t find (my|the)\b",
    r"\bhow did i get here\b",
    r"\bwhy am i here\b",
    r"\bwhen is (mum|mom|dad|mother|father) coming\b",
    r"\bi want to go home\b",
    r"\bnothing makes sense\b",
]

_DISTRESS_PATTERNS = [
    r"\b(i'?m|i am|feel|feeling) (so |very |a bit |really )?(scared|afraid|frightened|nervous|worried|anxious|panicky|stressed|uneasy|restless)\b",
    r"\bsomething (bad|terrible) (is going to|will) happen\b",
    r"\bsomeone (is|was) (in|in my|stealing|taking)\b",
    r"\bi can'?t (breathe|calm down|stop worrying)\b",
    r"\bhelp me\b",
]

# Positive but low-energy wording ("peaceful", "settled", "resting") describes
# calm rather than happiness. Emotion models trained on social media put all
# positive text under joy, so this splits positive mass by arousal.
_CALM_PATTERNS = [
    r"\b(calm|peaceful|relaxed|rested|settled|steady|content|comfortable|cosy|cozy)\b",
    r"\bat (ease|peace)\b",
    r"\b(i'?m|i am|feel|feeling|all is) (fine|okay|ok|alright|all right|well)\b",
    r"\b(resting|sitting|quiet(ly)?|nap|as usual|ordinary|nothing (much|to worry))\b",
]
_EXCITED_PATTERNS = [
    r"\b(so|very|really) (happy|glad)\b",
    r"\b(excited|thrilled|delighted|wonderful|fantastic|amazing|great|brilliant|love|loved|fun|joy|laugh(ed|ing)?)\b",
    r"!",
]

_COMPILED_CONFUSION = [re.compile(p, re.IGNORECASE) for p in _CONFUSION_PATTERNS]
_COMPILED_DISTRESS = [re.compile(p, re.IGNORECASE) for p in _DISTRESS_PATTERNS]
_COMPILED_CALM = [re.compile(p, re.IGNORECASE) for p in _CALM_PATTERNS]
_COMPILED_EXCITED = [re.compile(p, re.IGNORECASE) for p in _EXCITED_PATTERNS]


@dataclass
class CueResult:
    confusion_hits: List[str] = field(default_factory=list)
    distress_hits: List[str] = field(default_factory=list)
    calm_hits: List[str] = field(default_factory=list)
    excited: bool = False

    @property
    def confusion_strength(self) -> float:
        # One clear disorientation phrase is strong evidence; two is decisive.
        return min(1.0, 0.55 * len(self.confusion_hits))

    @property
    def distress_strength(self) -> float:
        return min(1.0, 0.45 * len(self.distress_hits))

    @property
    def calm_share(self) -> float:
        """Share of the happy probability that is really calm."""
        if self.excited or not self.calm_hits:
            return 0.0
        return min(0.85, 0.5 + 0.2 * (len(self.calm_hits) - 1))

    def as_dict(self) -> Dict[str, object]:
        return {
            "confusion": self.confusion_hits,
            "distress": self.distress_hits,
            "calm": self.calm_hits,
        }


def detect_cues(text: str) -> CueResult:
    text = (text or "").replace("’", "'")
    result = CueResult()
    for pattern in _COMPILED_CONFUSION:
        match = pattern.search(text)
        if match:
            result.confusion_hits.append(match.group(0))
    for pattern in _COMPILED_DISTRESS:
        match = pattern.search(text)
        if match:
            result.distress_hits.append(match.group(0))
    for pattern in _COMPILED_CALM:
        match = pattern.search(text)
        if match:
            result.calm_hits.append(match.group(0))
    result.excited = any(p.search(text) for p in _COMPILED_EXCITED)
    return result


def apply_cues(dist: Dict[str, float], cues: CueResult) -> Dict[str, float]:
    """Blend cue evidence into a text distribution (convex mixture)."""
    out = dict(dist)
    share = cues.calm_share
    if share > 0:
        moved = out["happy"] * share
        out["happy"] -= moved
        out["calm"] += moved
    c = cues.confusion_strength
    if c > 0:
        out = {k: v * (1 - c) for k, v in out.items()}
        out["confused"] += c
    d = cues.distress_strength
    if d > 0:
        out = {k: v * (1 - d) for k, v in out.items()}
        out["anxious"] += d
    total = sum(out.values()) or 1.0
    return {k: v / total for k, v in out.items()}
