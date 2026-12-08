"""Evaluate the text emotion pipeline (Module 2, FE-1).

Usage (from emotion_service/):
    python -m evaluation.evaluate_text                 # dementia benchmark
    python -m evaluation.evaluate_text --dair 2000     # + dair-ai/emotion test

Reports accuracy and macro-F1 for every stage of the pipeline so the effect
of each component (second model, dementia cue detector) is visible.
The auxiliary-model weight is chosen on the `dev` split only; the numbers
that matter are on the `test` split.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

from sklearn.metrics import accuracy_score, classification_report, confusion_matrix, f1_score

from app import text_model
from app.confusion import apply_cues, detect_cues
from app.labels import EKMAN_MAP, GO_EMOTIONS_MAP, STATES, map_scores, normalize, top_state

HERE = Path(__file__).parent


def load_benchmark():
    with open(HERE / "data" / "dementia_text_benchmark.csv", encoding="utf8") as f:
        return list(csv.DictReader(f))


def raw_distributions(texts):
    primary, aux = [], []
    for t in texts:
        primary.append(map_scores(text_model._scores(text_model._primary(), t), EKMAN_MAP))
        aux.append(map_scores(text_model._scores(text_model._auxiliary(), t), GO_EMOTIONS_MAP))
    return primary, aux


def predict(primary, aux, texts, w, cues=True):
    preds = []
    for p, a, t in zip(primary, aux, texts):
        d = normalize({k: (1 - w) * p[k] + w * a[k] for k in STATES})
        if cues:
            d = apply_cues(d, detect_cues(t))
        preds.append(top_state(d)[0])
    return preds


def score(y, p, labels):
    return {
        "accuracy": round(accuracy_score(y, p), 4),
        "macro_f1": round(f1_score(y, p, labels=labels, average="macro", zero_division=0), 4),
    }


def evaluate_benchmark():
    rows = load_benchmark()
    dev = [r for r in rows if r["split"] == "dev"]
    report = {}
    for split in ("test", "test2"):
        report[split] = _evaluate_split(rows, split)
    return report


def _evaluate_split(rows, split):
    dev = [r for r in rows if r["split"] == "dev"]
    test = [r for r in rows if r["split"] == split]

    dev_p, dev_a = raw_distributions([r["text"] for r in dev])
    test_texts = [r["text"] for r in test]
    test_p, test_a = raw_distributions(test_texts)
    y_dev = [r["label"] for r in dev]
    y_test = [r["label"] for r in test]

    # Choose the auxiliary weight on dev only.
    grid = [0.0, 0.2, 0.35, 0.5, 0.65]
    dev_scores = {
        w: f1_score(y_dev, predict(dev_p, dev_a, [r["text"] for r in dev], w), labels=list(STATES), average="macro")
        for w in grid
    }
    best_w = max(grid, key=lambda w: (round(dev_scores[w], 4), -abs(w - 0.35)))

    stages = {
        "1. j-hartmann DistilRoBERTa only": predict(test_p, test_a, test_texts, 0.0, cues=False),
        "2. GoEmotions RoBERTa only": predict(test_p, test_a, test_texts, 1.0, cues=False),
        f"3. Ensemble (aux weight {best_w})": predict(test_p, test_a, test_texts, best_w, cues=False),
        "4. Ensemble + dementia cues (final)": predict(test_p, test_a, test_texts, best_w, cues=True),
    }
    report = {
        "dataset": f"CogniCare dementia-context benchmark ({split} split)",
        "n_test": len(test),
        "dev_macro_f1_by_aux_weight": {str(k): round(v, 4) for k, v in dev_scores.items()},
        "chosen_aux_weight": best_w,
        "stages": {name: score(y_test, p, list(STATES)) for name, p in stages.items()},
    }
    final = stages["4. Ensemble + dementia cues (final)"]
    print(json.dumps(report, indent=2))
    print("\nFinal pipeline, per class (test split):")
    print(classification_report(y_test, final, labels=list(STATES), zero_division=0))
    print("Confusion matrix (rows = true, cols = predicted):", list(STATES))
    print(confusion_matrix(y_test, final, labels=list(STATES)))
    errors = [(t, y, p) for t, y, p in zip(test_texts, y_test, final) if y != p]
    if errors:
        print("\nMisclassified:")
        for t, y, p in errors:
            print(f"  [{y} -> {p}] {t}")
    return report


DAIR_LABELS = {0: "sad", 1: "happy", 2: "happy", 3: "angry", 4: "anxious"}  # 5 = surprise, skipped


def evaluate_dair(limit: int):
    """dair-ai/emotion test split. NOTE: the j-hartmann model was trained on
    this dataset, so its numbers here are optimistic; it is reported only as a
    familiar reference point."""
    from datasets import load_dataset

    ds = load_dataset("dair-ai/emotion", split="test")
    rows = [r for r in ds if r["label"] in DAIR_LABELS][:limit]
    texts = [r["text"] for r in rows]
    y = [DAIR_LABELS[r["label"]] for r in rows]
    p, a = raw_distributions(texts)
    labels = ["happy", "sad", "angry", "anxious"]
    out = {
        "dataset": f"dair-ai/emotion test (n={len(rows)}, surprise excluded)",
        "j-hartmann only": score(y, predict(p, a, texts, 0.0, cues=False), labels),
        "final pipeline": score(y, predict(p, a, texts, text_model.settings.text_aux_weight), labels),
    }
    print(json.dumps(out, indent=2))
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--dair", type=int, default=0, help="also evaluate N dair-ai/emotion samples")
    parser.add_argument("--out", default=str(HERE / "results" / "text_results.json"))
    args = parser.parse_args()
    results = {"benchmark": evaluate_benchmark()}
    if args.dair:
        results["dair"] = evaluate_dair(args.dair)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.out).write_text(json.dumps(results, indent=2))
