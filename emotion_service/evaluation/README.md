# Module 2 — Accuracy evaluation

All numbers below were measured on this machine (Dec 2026, CPU) with the
scripts in this folder. Raw results are in `results/*.json`.

## Summary

| Modality | Test data | Baseline | **Final** |
|---|---|---|---|
| Text (6 states) | Dementia-context benchmark, fresh `test2` split (48) | 77.1% (single model) | **97.9%** |
| Text (6 states) | Dementia-context benchmark, `test` split (96) | 74.0% | **92.7%** |
| Text (4 states) | dair-ai/emotion test (1,934)* | 91.2% | 90.5% |
| Text, offline on phone | Dementia benchmark `test2` / `test` | – | 83.3% / 71.9% |
| Face, real-world photos (6 states) | RAF-DB test half (600), unseen by every candidate | 63.3% (previous ViT) | **75.5%** |
| Face, full live-camera pipeline | RAF-DB faces in synthetic tilted camera frames (600) | – | **73.2%** (face found 98.2%) |
| Voice tone (5 states) | RAVDESS, unseen actors 19–24 (264) | 37.5% (off-the-shelf head) | **78.4%** |

\* j-hartmann was trained on dair-ai/emotion, so this is only a familiar
reference, not an independent test.

## Text — `python -m evaluation.evaluate_text --dair 2000`

`data/dementia_text_benchmark.csv` has sentences written in the way older
adults with dementia talk about their day, labelled with the six app states.
Public datasets were not used as the main test because both pretrained text
models were trained on them.

- `dev` (48): used to choose the ensemble weight (0.65).
- `test` (96): held out. Its errors were inspected once, which led to the
  calm-vs-happy (arousal) cue and removing "why" from the disorientation
  pattern, so 92.7% is slightly optimistic.
- `test2` (48): written after that change and never used for any decision:
  **97.9%** is the clean number. With 48 sentences the uncertainty is about
  ±4 points.

| Stage (test2) | Accuracy | Macro-F1 |
|---|---|---|
| j-hartmann DistilRoBERTa only | 77.1% | 73.2% |
| GoEmotions RoBERTa only | 89.6% | 89.4% |
| Ensemble (0.65) | 89.6% | 89.4% |
| **Ensemble + dementia cues** | **97.9%** | **97.9%** |

## Face — live camera

The face check-in now uses the **live front camera**: the app sends frames
to `/analyze/face/live` about three times a second, shows the time-smoothed
expression on screen, and the check-in sends the best 6 frames of the last
15 seconds to `/analyze/multimodal`, where they are combined (weighted by
quality x certainty). One blink, mid-word mouth shape or blurred frame can
no longer decide the result.

### Choosing the model — `python -m evaluation.benchmark_face_models --per-dataset 1200`

Six candidate models were scored on 1,200 random **RAF-DB** test faces
(real-world colour photos, the closest public match to a phone camera; none
of the candidates was trained on RAF-DB). The set is split in half: `dev`
for decisions, `test` never used for any. Accuracy over the six app states:

| Model | Trained on | RAF-DB test | Speed (CPU) |
|---|---|---|---|
| trpakov/vit-face-expression (previous) | FER2013 | 63.3% | ~450 ms |
| mo-thecreator/vit-Facial-Expression-Recognition | FER2013+MMI+AffectNet | 67.3% | ~440 ms |
| dima806/facial_emotions_image_detection | unknown | 58.0% | ~450 ms |
| HSEmotion EfficientNet-B2 | AffectNet | 63.5% | ~90 ms |
| HSEmotion EfficientNet-B0 (AFEW video) | AffectNet+AFEW | 69.7% | ~80 ms |
| **HSEmotion EfficientNet-B0 multi-task** | AffectNet | **75.5%** (7-class 74.5%) | **~80 ms** |
| Best ensemble on `dev` (ViT-AffectNet + B0-AFEW + B0-MTL) | – | 74.2% | ~600 ms |

The `dev` split preferred a three-model ensemble, but on the `test` half it
was not better than HSEmotion B0-MTL alone (74.2% vs 75.5%; over all 1,200
faces 74.7% vs 74.2%, within noise) and is ~7x slower, which makes the live
view lag. The service therefore runs **HSEmotion B0-MTL** alone
(`FACE_ENSEMBLE=hse-b0-mtl:1`); the ensemble can be switched on with
`FACE_ENSEMBLE=vit-fer-affectnet:1,hse-b0-afew:1,hse-b0-mtl:0.75`.

FER2013 (48x48 grayscale) is also reported in `results/face_benchmark.json`.
HSEmotion scores only ~57% there, while two ViTs score ~90%, far above the
best published FER2013 results (~76%), which indicates those models saw
FER2013 test images in training. FER2013 is therefore not used for the
decision; it is also unlike a phone camera (tiny grayscale crops).

### The whole pipeline — `python -m evaluation.evaluate_face --limit 600`

Each RAF-DB `test` face is placed in a 480x640 "camera frame" at a random
position and size, tilted up to +/-20 degrees like a hand-held phone,
JPEG-encoded, and sent through the real service code (YuNet detection, eye
alignment, quality checks, model):

| | Result |
|---|---|
| Face found | 98.2% |
| Accuracy (a missed face counts as wrong) | 73.2% |
| Same faces classified straight from the crop | 75.5% |

Improvements over the previous photo pipeline: YuNet CNN face detector
instead of Haar cascades, rotation so the eyes are level, a frame rotated by
90 degrees is retried, a head-turn check (turned faces get less weight and
the patient is asked to look at the camera), and a crop margin tuned on
`dev` (tight crops, matching how HSEmotion was trained: 73.3% vs 64.5% with a
25% margin).

Per-class (RAF-DB, B0-MTL): happy and calm are strongest; fear (anxious)
and disgust are rare in the data and weakest (macro-F1 0.65).

## Voice — `python -m evaluation.train_voice`

Off-the-shelf IEMOCAP speech-emotion models do not transfer to other
speakers or recording conditions. On RAVDESS:

| Model (own classifier head) | Accuracy | Behaviour |
|---|---|---|
| superb/hubert-large-superb-er | 31–37.5% | ~80% of clips labelled "angry" |
| superb/wav2vec2-base-superb-er | 25% | 96% "angry" |
| superb/hubert-base-superb-er | 25% | 97% "angry" |

Volume normalisation made no difference (the feature extractor already
normalises), so the head itself was replaced: HuBERT-large is used as a
frozen encoder (layer 14, chosen by actor-grouped cross-validation on the
training actors), and a logistic-regression classifier is trained on
RAVDESS actors 1–18. Actors 19–24 are never seen in training or model
selection.

| Class | Precision | Recall | F1 |
|---|---|---|---|
| calm | 0.80 | 0.96 | 0.87 |
| happy | 0.92 | 0.69 | 0.79 |
| sad | 0.64 | 0.79 | 0.71 |
| angry | 0.87 | 0.83 | 0.85 |
| anxious | 0.73 | 0.56 | 0.64 |
| **overall** | | | **accuracy 78.4%, macro-F1 77.1%** |

Voice can now also detect *anxious* (from fearful speech), which the
IEMOCAP model could not. RAVDESS is acted speech by young adults, so
accuracy on real older voices will be lower; this is why voice keeps the
lowest fusion weight (0.6, vs face 0.85 and text 1.0).

## Limitations

- The text benchmark is small and self-written; it should be extended with
  real (anonymised) patient check-ins.
- No public dataset of emotions of people with dementia was available for
  face or voice. RAF-DB has few older faces; accuracy on older adults with
  dementia (reduced or masked facial expression) is expected to be lower.
- Multi-frame combining was not measured on video (no public dataset of
  phone-camera video with emotion labels was available); it is covered by
  unit tests.
- Multimodal fusion accuracy was not measured end to end, because no dataset
  has matching text, face and voice from the same moment. The fusion logic
  is covered by unit tests instead.
