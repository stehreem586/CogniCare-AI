"""End-to-end check of the live-camera face pipeline (Module 2, FE-1).

Usage (from emotion_service/):
    python -m evaluation.evaluate_face --limit 600

benchmark_face_models.py scores the expression models on ready-made face
crops. This script checks the whole path a camera frame takes in the app:
each RAF-DB test face (second half, never used to choose models) is placed
in a larger 480x640 "camera frame" at a random position and size, tilted by
up to +/-20 degrees like a hand-held phone, JPEG-encoded, and sent through
face_model.analyze_face (YuNet detection -> eye alignment -> quality checks
-> ensemble). It reports how often the face is found and the accuracy, and
compares with the same faces classified directly from the crop.
"""

from __future__ import annotations

import argparse
import io
import json
import random
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from sklearn.metrics import accuracy_score, f1_score

from app import face_model
from app.labels import EKMAN_MAP, map_scores, top_state
from evaluation.benchmark_face_models import TO_STATE, load_rafdb

HERE = Path(__file__).parent


def camera_frame(face: np.ndarray, rng: random.Random) -> bytes:
    h, w = 640, 480
    side = rng.randint(150, 300)
    face = cv2.resize(face, (side, side))
    # Background: blurred, darkened copy of the face scaled up (skin-like
    # colours and texture, but no second detectable face).
    bg = cv2.GaussianBlur(cv2.resize(face, (w, h)), (0, 0), 25)
    bg = (bg * 0.6).astype(np.uint8)
    x = rng.randint(0, w - side)
    y = rng.randint(0, h - side)
    frame = bg.copy()
    frame[y : y + side, x : x + side] = face
    angle = rng.uniform(-20, 20)
    m = cv2.getRotationMatrix2D((x + side / 2, y + side / 2), angle, 1.0)
    frame = cv2.warpAffine(frame, m, (w, h), borderMode=cv2.BORDER_REPLICATE)
    buf = io.BytesIO()
    Image.fromarray(frame).save(buf, format="JPEG", quality=85)
    return buf.getvalue()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--limit", type=int, default=600)
    parser.add_argument("--per-dataset", type=int, default=1200,
                        help="must match the benchmark so the test half is the same")
    args = parser.parse_args()

    rows = load_rafdb(args.per_dataset)
    rows = rows[len(rows) // 2 :][: args.limit]  # test half only
    rng = random.Random(3)

    y, pipeline, direct = [], [], []
    found = 0
    for img, label in rows:
        rgb = np.asarray(img.convert("RGB"))
        truth = TO_STATE[label]
        result = face_model.analyze_face(camera_frame(rgb, rng))
        p7 = face_model.classify_face({m: rgb for m in (0.0, 0.18)})
        direct_state = top_state(map_scores(dict(zip(face_model.SEVEN, p7.tolist())), EKMAN_MAP))[0]
        y.append(truth)
        direct.append(direct_state)
        if result.available:
            found += 1
            pipeline.append(result.state)
        else:
            pipeline.append("none")  # counted as wrong

    report = {
        "dataset": f"RAF-DB test half, placed in synthetic tilted camera frames (n={len(y)})",
        "ensemble": face_model.ensemble(),
        "face_found_rate": round(found / len(y), 4),
        "pipeline_accuracy": round(accuracy_score(y, pipeline), 4),
        "pipeline_macro_f1": round(f1_score(y, pipeline, average="macro", labels=sorted(set(y))), 4),
        "direct_crop_accuracy": round(accuracy_score(y, direct), 4),
    }
    print(json.dumps(report, indent=2))
    out = HERE / "results" / "face_results.json"
    out.write_text(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
