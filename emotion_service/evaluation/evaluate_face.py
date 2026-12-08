"""Evaluate the facial expression classifier (Module 2, FE-1).

Usage (from emotion_service/):
    python -m evaluation.evaluate_face --limit 1500

Uses the FER2013 test split from the Hugging Face hub. FER2013 images are
already 48x48 grayscale face crops, so face detection is skipped and the
classifier stage is measured directly, with and without the mirror-image
test-time augmentation that the service uses.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageOps
from sklearn.metrics import accuracy_score, classification_report, f1_score

from app import face_model
from app.labels import EKMAN_MAP, STATES, map_scores, normalize, top_state

HERE = Path(__file__).parent

# Dataset ids tried in order; FER2013 mirrors on the hub differ in schema.
CANDIDATES = [
    ("AutumnQiu/fer2013", "test"),
    ("Jeneral/fer-2013", "test"),
    ("3una/Fer2013", "test"),
]
FER_NAMES = ["angry", "disgust", "fear", "happy", "sad", "surprise", "neutral"]
TO_STATE = {"angry": "angry", "disgust": "angry", "fear": "anxious", "happy": "happy",
            "sad": "sad", "surprise": "confused", "neutral": "calm"}


def load_fer(limit: int):
    from datasets import load_dataset

    last = None
    for name, split in CANDIDATES:
        try:
            ds = load_dataset(name, split=split)
        except Exception as e:  # try the next mirror
            last = e
            continue
        image_col = next(c for c in ds.column_names if c in ("image", "img", "pixels"))
        label_col = next(c for c in ds.column_names if c in ("label", "labels", "emotion"))
        names = ds.features[label_col].names if hasattr(ds.features[label_col], "names") else FER_NAMES
        ds = ds.shuffle(seed=7).select(range(min(limit, len(ds))))
        return name, ds, image_col, label_col, names
    raise RuntimeError(f"No FER2013 mirror could be loaded: {last}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--limit", type=int, default=1500)
    args = parser.parse_args()

    name, ds, image_col, label_col, names = load_fer(args.limit)
    classifier = face_model._classifier()
    y, raw_true, raw_pred, single, tta = [], [], [], [], []
    for row in ds:
        label = str(names[row[label_col]]).lower()
        if label not in TO_STATE:
            continue
        img = row[image_col]
        if not isinstance(img, Image.Image):
            continue
        crop = img.convert("L").convert("RGB").resize((224, 224))
        out = classifier(crop)
        raw_pred.append(max(out, key=lambda o: o["score"])["label"].lower())
        a = map_scores(out, EKMAN_MAP)
        b = map_scores(classifier(ImageOps.mirror(crop)), EKMAN_MAP)
        single.append(top_state(a)[0])
        tta.append(top_state(normalize({k: (a[k] + b[k]) / 2 for k in STATES}))[0])
        y.append(TO_STATE[label])
        raw_true.append(label)
    results = {
        "dataset": f"{name} test (n={len(y)})",
        "model": face_model.settings.face_model,
        "fer2013_7class_accuracy": round(accuracy_score(raw_true, raw_pred), 4),
        "app_states_single": {
            "accuracy": round(accuracy_score(y, single), 4),
            "macro_f1": round(f1_score(y, single, average="macro"), 4),
        },
        "app_states_with_mirror_tta": {
            "accuracy": round(accuracy_score(y, tta), 4),
            "macro_f1": round(f1_score(y, tta, average="macro"), 4),
        },
    }
    print(json.dumps(results, indent=2))
    print(classification_report(y, tta, labels=list(STATES), zero_division=0))
    out = HERE / "results" / "face_results.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
