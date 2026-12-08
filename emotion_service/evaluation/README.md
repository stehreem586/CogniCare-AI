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
| Face (7 FER classes) | FER2013 test (1,500) | – | **72.6%** |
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

## Face — `python -m evaluation.evaluate_face --limit 1500`

`trpakov/vit-face-expression` on 1,500 random FER2013 test images: 72.6%
(7 classes), 72.7% after mapping to app states (macro-F1 71.5%). The best
published FER2013 results are about 73–76%. Mirror test-time augmentation
was tried and removed (72.3%, no gain). Strong classes: happy (F1 0.92),
surprise→confused (0.77), angry (0.73); weakest: fear→anxious (0.58),
sad (0.61). FER2013 crops skip face detection; in the app the photo first
goes through OpenCV face detection and quality checks.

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
  face or voice.
- Multimodal fusion accuracy was not measured end to end, because no dataset
  has matching text, face and voice from the same moment. The fusion logic
  is covered by unit tests instead.
