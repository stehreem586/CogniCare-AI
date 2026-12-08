"""Train the speech-tone classifier (Module 2, FE-2).

Off-the-shelf speech-emotion models trained on IEMOCAP do not transfer:
on RAVDESS they label ~80-97% of clips "angry" (25-31% accuracy, see
evaluation/README.md). So the pretrained HuBERT-large network is used only as
a frozen feature extractor and a small classifier is trained on top.

Speaker-independent protocol: actors 1-18 train, actors 19-24 are held out
and never seen during training or model selection.

Usage (from emotion_service/):
    python -m evaluation.train_voice
Writes models/voice_head.joblib and evaluation/results/voice_results.json.
"""

from __future__ import annotations

import io
import json
from pathlib import Path

import joblib
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix, f1_score
from sklearn.model_selection import GroupKFold
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

from app import voice_model

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "evaluation" / "results" / "ravdess_features.npz"
LABELS = {"neutral": "calm", "calm": "calm", "happy": "happy", "sad": "sad",
          "angry": "angry", "fearful": "anxious"}
CLASSES = ["calm", "happy", "sad", "angry", "anxious"]
TEST_ACTORS = set(range(19, 25))


def extract():
    if CACHE.exists():
        d = np.load(CACHE)
        return d["X"], d["y"], d["actor"]
    from datasets import Audio, load_dataset

    ds = load_dataset("xbgoose/ravdess", split="train", streaming=True)
    ds = ds.cast_column("audio", Audio(decode=False))
    X, y, actors = [], [], []
    for i, row in enumerate(ds):
        if row.get("vocal_channel", "speech") != "speech" or row["emotion"] not in LABELS:
            continue
        audio, rate = sf.read(io.BytesIO(row["audio"]["bytes"]), dtype="float32", always_2d=True)
        audio = audio.mean(axis=1)
        if rate != 16000:
            from math import gcd
            g = gcd(rate, 16000)
            audio = resample_poly(audio, 16000 // g, rate // g).astype("float32")
        X.append(voice_model.embed_layers(voice_model.prepare(audio)))
        y.append(LABELS[row["emotion"]])
        actors.append(int(row["actor"]))
        if len(y) % 100 == 0:
            print(f"  {len(y)} clips", flush=True)
    X, y, actors = np.stack(X), np.array(y), np.array(actors)
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(CACHE, X=X, y=y, actor=actors)
    return X, y, actors


def make_clf(c):
    return make_pipeline(StandardScaler(), LogisticRegression(C=c, max_iter=3000, class_weight="balanced"))


def main():
    X, y, actor = extract()  # X: (clips, layers, dim)
    train = np.array([a not in TEST_ACTORS for a in actor])
    print(f"clips={len(y)} train={train.sum()} held-out={(~train).sum()} layers={X.shape[1]}")

    # Model selection (layer, C) by actor-grouped CV on the training actors only.
    cv = GroupKFold(n_splits=6)
    best = None
    for layer in range(4, X.shape[1], 2):
        for c in (0.01, 0.05, 0.2):
            scores = []
            for tr, va in cv.split(X[train], y[train], actor[train]):
                clf = make_clf(c).fit(X[train][tr, layer], y[train][tr])
                scores.append(f1_score(y[train][va], clf.predict(X[train][va, layer]), average="macro"))
            s = float(np.mean(scores))
            if best is None or s > best[0]:
                best = (s, layer, c)
    cv_f1, layer, c = best
    print(f"selected layer={layer} C={c} (cv macro-F1 {cv_f1:.3f})")

    clf = make_clf(c).fit(X[train, layer], y[train])
    pred = clf.predict(X[~train, layer])
    acc = accuracy_score(y[~train], pred)
    f1 = f1_score(y[~train], pred, average="macro")
    print(classification_report(y[~train], pred, labels=CLASSES, zero_division=0))
    print("confusion (rows=true):", CLASSES)
    print(confusion_matrix(y[~train], pred, labels=CLASSES))

    # Final head: refit on every actor (the held-out score above stands).
    final = make_clf(c).fit(X[:, layer], y)
    out = ROOT / "models" / "voice_head.joblib"
    out.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump({"layer": int(layer), "classifier": final, "classes": list(final.classes_),
                 "encoder": voice_model.settings.voice_model}, out)

    results = {
        "dataset": "RAVDESS speech, speaker-independent (train actors 1-18, test actors 19-24)",
        "n_test": int((~train).sum()),
        "classes": CLASSES,
        "encoder": voice_model.settings.voice_model,
        "selected_layer": int(layer),
        "cv_macro_f1": round(cv_f1, 4),
        "trained_head": {"accuracy": round(acc, 4), "macro_f1": round(f1, 4)},
        "baseline_offtheshelf_4class": {"accuracy": 0.375, "note": "same model's own classifier head, 240 RAVDESS clips"},
    }
    (ROOT / "evaluation" / "results" / "voice_results.json").write_text(json.dumps(results, indent=2))
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
