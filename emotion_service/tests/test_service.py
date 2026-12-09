"""Fast tests: label mapping, cue detection, fusion and the API contract.

The transformer models are replaced with stubs, so these run without
downloading anything:  python -m pytest tests -q
"""

from __future__ import annotations

import io

import numpy as np
import pytest
import soundfile as sf
from fastapi.testclient import TestClient

from app import face_model, main, text_model, voice_model
from app.confusion import apply_cues, detect_cues
from app.fusion import fuse
from app.labels import EKMAN_MAP, GO_EMOTIONS_MAP, STATES, map_scores
from app.result import ModalityResult, unavailable


def dist(**kw):
    d = {s: 0.0 for s in STATES}
    d.update(kw)
    total = sum(d.values())
    return {k: v / total for k, v in d.items()}


# ---------------------------------------------------------------- labels

def test_every_mapping_row_sums_to_one():
    for mapping in (EKMAN_MAP, GO_EMOTIONS_MAP):
        for label, row in mapping.items():
            assert abs(sum(row.values()) - 1) < 1e-9, label
            assert set(row) <= set(STATES)


def test_map_scores_accepts_pipeline_output():
    out = map_scores([{"label": "joy", "score": 0.7}, {"label": "neutral", "score": 0.3}], EKMAN_MAP)
    assert out["happy"] == pytest.approx(0.7)
    assert out["calm"] == pytest.approx(0.3)


# ---------------------------------------------------------------- cues

@pytest.mark.parametrize(
    "text",
    ["Where am I?", "Who are you? I don't know you.", "What day is it", "I can't remember how I got here"],
)
def test_confusion_cues_detected(text):
    assert detect_cues(text).confusion_hits


def test_no_cues_in_ordinary_text():
    cues = detect_cues("I had a lovely cup of tea with my daughter.")
    assert not cues.confusion_hits and not cues.distress_hits


def test_cues_shift_distribution():
    shifted = apply_cues(dist(calm=1), detect_cues("Where am I? Who are you?"))
    assert max(shifted, key=shifted.get) == "confused"
    assert sum(shifted.values()) == pytest.approx(1)


# ---------------------------------------------------------------- fusion

def mr(modality, quality=1.0, **kw):
    return ModalityResult(modality=modality, available=True, distribution=dist(**kw), quality=quality)


def test_fusion_agreement():
    out = fuse([mr("text", happy=8, calm=2), mr("face", happy=7, calm=3)])
    assert out["state"] == "happy" and out["agreement"] == 1


def test_fusion_ignores_unavailable():
    out = fuse([mr("text", sad=9, calm=1), unavailable("face", "no face")])
    assert out["state"] == "sad" and out["modalitiesUsed"] == ["text"]


def test_voice_cannot_vote_on_confusion():
    out = fuse([mr("text", confused=8, calm=2), mr("voice", calm=9, sad=1)])
    assert out["state"] == "confused"


def test_fusion_nothing_usable():
    assert fuse([unavailable("face", "x")])["available"] is False


# ---------------------------------------------------------------- API

@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr(
        text_model, "analyze_text",
        lambda t: ModalityResult("text", True, dist(anxious=6, calm=4) if "scared" in t else dist(calm=1, happy=1)),
    )
    monkeypatch.setattr(face_model, "analyze_face", lambda b: ModalityResult("face", True, dist(anxious=7, sad=3)))
    monkeypatch.setattr(
        voice_model, "analyze_voice",
        lambda b, with_transcript=True: (ModalityResult("voice", True, dist(sad=5, calm=5)), "I am scared"),
    )
    return TestClient(main.app)


def wav_bytes(seconds=1.0):
    buf = io.BytesIO()
    t = np.linspace(0, seconds, int(16000 * seconds), endpoint=False)
    sf.write(buf, (0.3 * np.sin(2 * np.pi * 220 * t)).astype("float32"), 16000, format="WAV")
    return buf.getvalue()


def test_health(client):
    body = client.get("/health").json()
    assert body["status"] == "ok" and body["states"] == list(STATES)


def test_text_endpoint(client):
    body = client.post("/analyze/text", json={"text": "I feel scared"}).json()
    assert body["result"]["state"] == "anxious"
    assert body["modalities"]["text"]["available"] is True


def test_multimodal_merges_transcript_into_text(client):
    files = {"image": ("f.jpg", b"jpg", "image/jpeg"), "audio": ("v.wav", wav_bytes(), "audio/wav")}
    body = client.post("/analyze/multimodal", data={"text": "hello"}, files=files).json()
    assert set(body["modalities"]) == {"text", "face", "voice"}
    assert body["transcript"] == "I am scared"
    assert body["result"]["state"] == "anxious"


def test_multimodal_requires_input(client):
    assert client.post("/analyze/multimodal").status_code == 400


def test_upload_limit(client, monkeypatch):
    monkeypatch.setattr(main.settings.__class__, "max_upload_mb", 0.0001, raising=False)
    object.__setattr__(main.settings, "max_upload_mb", 0.0001)
    try:
        r = client.post("/analyze/face", files={"image": ("f.jpg", b"x" * 1000, "image/jpeg")})
        assert r.status_code == 413
    finally:
        object.__setattr__(main.settings, "max_upload_mb", 8.0)


# ---------------------------------------------------------------- input checks (no models)

def test_face_rejects_unreadable_image():
    assert face_model.analyze_face(b"not an image").available is False


def test_voice_rejects_silence():
    buf = io.BytesIO()
    sf.write(buf, np.zeros(16000, dtype="float32"), 16000, format="WAV")
    result, transcript = voice_model.analyze_voice(buf.getvalue())
    assert result.available is False and transcript is None


def test_voice_decodes_and_resamples():
    buf = io.BytesIO()
    sf.write(buf, np.zeros(44100, dtype="float32"), 44100, format="WAV")
    audio, rate = voice_model.decode_audio(buf.getvalue())
    assert rate == 16000 and abs(len(audio) - 16000) <= 2


# ---------------------------------------------------------------- live face

def frame(quality=1.0, **kw):
    return ModalityResult("face", True, dist(**kw), quality=quality, details={"notes": []})


def test_combine_frames_ignores_frames_without_a_face():
    out = face_model.combine_frames([frame(happy=9, calm=1), unavailable("face", "No face"), frame(happy=8, sad=2)])
    assert out.available and out.state == "happy"
    assert out.details["framesUsed"] == 2 and out.details["framesTotal"] == 3


def test_combine_frames_trusts_clear_frames_more():
    out = face_model.combine_frames([frame(quality=0.1, sad=9, calm=1), frame(quality=1.0, calm=8, sad=2)])
    assert out.state == "calm"


def test_combine_frames_all_missing_keeps_reason():
    out = face_model.combine_frames([unavailable("face", "No face was found.")] * 3)
    assert out.available is False and out.reason == "No face was found."


def test_head_turn():
    straight = face_model.Face(box=(0, 0, 100, 100), right_eye=(30, 40), left_eye=(70, 40), nose=(50, 60))
    turned = face_model.Face(box=(0, 0, 100, 100), right_eye=(30, 40), left_eye=(70, 40), nose=(68, 60))
    assert face_model.head_turn(straight) < 0.05
    assert face_model.head_turn(turned) > 0.5


def test_align_levels_the_eyes_and_crops_square():
    rgb = np.zeros((200, 200, 3), dtype=np.uint8)
    tilted = face_model.Face(box=(60, 60, 80, 80), right_eye=(80, 90), left_eye=(120, 110), nose=(100, 110))
    crops = face_model.align_and_crop(rgb, tilted, [0.0, 0.18])
    assert crops[0.0].shape[0] == crops[0.0].shape[1] == 80
    assert crops[0.18].shape[0] > 80


def test_ensemble_setting_is_validated(monkeypatch):
    object.__setattr__(main.settings, "face_ensemble", "nope:1")
    try:
        with pytest.raises(ValueError):
            face_model.ensemble()
    finally:
        object.__setattr__(main.settings, "face_ensemble", "hse-b0-mtl:1")


def test_live_frame_endpoint(client):
    body = client.post("/analyze/face/live", files={"image": ("f.jpg", b"jpg", "image/jpeg")}).json()
    assert body["face"]["available"] is True and body["face"]["state"] == "anxious"


def test_multimodal_combines_several_frames(client, monkeypatch):
    seen = []

    def fake(b):
        seen.append(b)
        return frame(happy=9, calm=1)

    monkeypatch.setattr(face_model, "analyze_face", fake)
    files = [("image", (f"f{i}.jpg", bytes([i + 1]) * 10, "image/jpeg")) for i in range(4)]
    body = client.post("/analyze/multimodal", files=files).json()
    assert len(seen) == 4
    assert body["modalities"]["face"]["details"]["framesUsed"] == 4
    assert body["result"]["state"] == "happy"


def test_face_without_a_face_is_rejected():
    buf = io.BytesIO()
    from PIL import Image

    Image.fromarray(np.full((240, 320, 3), 128, dtype=np.uint8)).save(buf, format="JPEG")
    out = face_model.analyze_face(buf.getvalue())
    assert out.available is False and "No face" in out.reason
