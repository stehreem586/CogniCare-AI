"""Compare facial-expression models and choose the face ensemble (Module 2, FE-1).

Usage (from emotion_service/):
    python -m evaluation.benchmark_face_models --per-dataset 1200

Datasets (Hugging Face hub):
  * RAF-DB test  - real-world colour photos of faces (the closest public
                   match to a phone's front camera). None of the candidates
                   below was trained on RAF-DB.
  * FER2013 test - 48x48 grayscale faces. The ViT candidates were trained on
                   FER2013 *train*, so this set flatters them; it is reported
                   for comparison with the earlier evaluation only.

Each dataset is shuffled with a fixed seed and split in half:
  dev  - used to choose which models enter the ensemble and their weights;
  test - never used for any decision; the numbers in the README come from it.

Every model's class probabilities are cached in results/face_probs_*.npz so
ensembles can be re-scored without running the models again.
"""

from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

import numpy as np
from PIL import Image
from sklearn.metrics import accuracy_score, f1_score

from app import face_model
from app.labels import STATES

HERE = Path(__file__).parent
RESULTS = HERE / "results"

# RAF-DB basic-expression label ids (1-based in the original release).
RAF_NAMES = {1: "surprise", 2: "fear", 3: "disgust", 4: "happy", 5: "sad", 6: "angry", 7: "neutral"}
FER_NAMES = ["angry", "disgust", "fear", "happy", "sad", "surprise", "neutral"]
TO_STATE = {"angry": "angry", "disgust": "angry", "fear": "anxious", "happy": "happy",
            "sad": "sad", "surprise": "confused", "neutral": "calm"}
# Same 7 classes, used for the raw 7-class accuracy that papers report.
SEVEN = ["angry", "disgust", "fear", "happy", "sad", "surprise", "neutral"]


def load_rafdb(n: int):
    from datasets import load_dataset

    ds = load_dataset("elipaluma/RAF-DB_Kaggle", split="test").shuffle(seed=11)
    ds = ds.select(range(min(n, len(ds))))
    labels = sorted(set(ds["label"]))
    offset = 1 if min(labels) == 1 else 0  # some mirrors are 0-based
    return [(row["image"], RAF_NAMES[row["label"] + (1 - offset)]) for row in ds]


def load_fer(n: int):
    from datasets import load_dataset

    ds = load_dataset("AutumnQiu/fer2013", split="test").shuffle(seed=7)
    ds = ds.select(range(min(n, len(ds))))
    names = ds.features["label"].names if hasattr(ds.features["label"], "names") else FER_NAMES
    return [(row["image"], str(names[row["label"]]).lower()) for row in ds]


def seven_class(raw: dict[str, float]) -> np.ndarray:
    """Collapse a model's raw label->prob onto the 7 basic classes."""
    alias = {"anger": "angry", "happiness": "happy", "joy": "happy", "sadness": "sad",
             "contempt": "disgust"}
    out = np.zeros(len(SEVEN))
    for label, p in raw.items():
        name = alias.get(label.lower(), label.lower())
        if name in SEVEN:
            out[SEVEN.index(name)] += p
    s = out.sum()
    return out / s if s > 0 else np.full(len(SEVEN), 1 / len(SEVEN))


def run_models(dataset: str, rows, models: list[str]) -> dict[str, np.ndarray]:
    cache = RESULTS / f"face_probs_{dataset}.npz"
    have = dict(np.load(cache)) if cache.exists() else {}
    for name in models:
        if name in have and len(have[name]) == len(rows):
            continue
        print(f"  running {name} on {dataset} ({len(rows)} faces)...", flush=True)
        probs = []
        for i, (img, _) in enumerate(rows):
            rgb = np.asarray(img.convert("RGB"))
            probs.append(seven_class(face_model.raw_scores(name, rgb)))
            if i and i % 200 == 0:
                print(f"    {i}", flush=True)
        have[name] = np.asarray(probs)
        np.savez(cache, **have)
    return have


def to_states(p7: np.ndarray) -> np.ndarray:
    """7-class probabilities -> app-state predictions (argmax over states)."""
    from app.labels import EKMAN_MAP, map_scores

    out = []
    for row in p7:
        dist = map_scores(dict(zip(SEVEN, row)), EKMAN_MAP)
        out.append(max(STATES, key=lambda s: dist[s]))
    return np.asarray(out)


def score(p7: np.ndarray, y7: list[str]) -> dict:
    pred7 = [SEVEN[i] for i in p7.argmax(1)]
    ys = [TO_STATE[l] for l in y7]
    ps = to_states(p7)
    return {
        "acc7": round(accuracy_score(y7, pred7), 4),
        "f1_7": round(f1_score(y7, pred7, average="macro"), 4),
        "acc_states": round(accuracy_score(ys, ps), 4),
        "f1_states": round(f1_score(ys, ps, average="macro"), 4),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--per-dataset", type=int, default=1200)
    parser.add_argument("--models", default=",".join(face_model.CANDIDATES))
    args = parser.parse_args()
    models = [m for m in args.models.split(",") if m]

    report: dict = {"models": models, "datasets": {}}
    data = {"rafdb": load_rafdb(args.per_dataset), "fer2013": load_fer(args.per_dataset)}
    probs = {k: run_models(k, rows, models) for k, rows in data.items()}

    for dataset, rows in data.items():
        y = [label for _, label in rows]
        half = len(y) // 2
        entry = {"n": len(y), "dev": {}, "test": {}}
        for m in models:
            entry["dev"][m] = score(probs[dataset][m][:half], y[:half])
            entry["test"][m] = score(probs[dataset][m][half:], y[half:])
        report["datasets"][dataset] = entry

    # Choose the ensemble on RAF-DB dev only (real-world photos): every subset
    # of up to 3 models, weights on a 0.25 grid, averaged probabilities.
    y = [label for _, label in data["rafdb"]]
    half = len(y) // 2
    best = None
    grid = [0.25, 0.5, 0.75, 1.0]
    for k in (1, 2, 3):
        for subset in itertools.combinations(models, k):
            for w in itertools.product(grid, repeat=k):
                if k > 1 and w[0] != 1.0:
                    continue  # fix the first weight; only ratios matter
                p = sum(wi * probs["rafdb"][m][:half] for wi, m in zip(w, subset))
                s = score(p, y[:half])
                key = (s["f1_states"], s["acc_states"])
                if best is None or key > best[0]:
                    best = (key, subset, w)
    _, subset, w = best
    dev_best = {m: wi for m, wi in zip(subset, w)}
    report["dev_best_ensemble"] = dev_best
    # What the service actually runs (FACE_ENSEMBLE). The dev-best ensemble
    # is reported next to it; see evaluation/README.md for why they differ.
    deployed = {m: wi for m, wi in face_model.ensemble().items() if m in models}
    report["deployed"] = deployed
    for tag, combo in (("DEV_BEST_ENSEMBLE", dev_best), ("DEPLOYED", deployed)):
        if not combo:
            continue
        for dataset, rows in data.items():
            y = [label for _, label in rows]
            half = len(y) // 2
            p = sum(wi * probs[dataset][m] for m, wi in combo.items())
            report["datasets"][dataset]["dev"][tag] = score(p[:half], y[:half])
            report["datasets"][dataset]["test"][tag] = score(p[half:], y[half:])
            report["datasets"][dataset].setdefault("all", {})[tag] = score(p, y)

    print(json.dumps(report, indent=2))
    RESULTS.mkdir(parents=True, exist_ok=True)
    (RESULTS / "face_benchmark.json").write_text(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
