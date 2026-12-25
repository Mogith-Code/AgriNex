"""Two checks that the parts fit together. They say nothing about quality.

- With small stand-in models: the API loads and uses model files.
- With the real training scripts on the made-up sample rows. This is skipped where
  scikit-learn or SHAP cannot run, for example when Windows blocks them. Run it in Colab.
"""
import os
import subprocess
import sys
import types
from pathlib import Path

import joblib
import numpy as np
import pytest
from app.config import Settings
from app.main import create_app
from fastapi.testclient import TestClient


class StandIn:
    """Says the same thing every time."""
    def __init__(self, chances):
        self.chances = np.array([chances], float)

    def predict_proba(self, x):
        assert not x.isna().to_numpy().any()
        return self.chances

    def predict(self, x):
        return self.chances.argmax(axis=1)


class DryBelow40:
    def predict(self, x):
        return (x["moisture"] < 40).to_numpy().astype(int)


def stand_ins(folder, monkeypatch):
    def put(name, model, features, classes):
        joblib.dump({"model": model, "features": features, "medians": {f: 1.0 for f in features}, "classes": classes}, folder / f"{name}.joblib")
    labels = ["kidneybeans", "maize", "mungbean", "rice"]
    put("crop_full", StandIn([.1, .8, .05, .05]), ["N", "P", "K", "temperature", "humidity", "ph", "rainfall"], labels)
    put("crop_sensors", StandIn([.7, .2, .05, .05]), ["temperature", "humidity", "ph", "rainfall"], labels)
    put("fertilizer", StandIn([.1, .9]), ["moisture", "N"], ["DAP", "Urea"])
    put("watering", DryBelow40(), ["moisture", "soil_temperature"], ["no", "yes"])

    class Explainer:
        def __init__(self, model):
            self.classes = model.chances.shape[1]

        def shap_values(self, row):
            return np.ones((1, row.shape[1], self.classes)) * np.arange(1, row.shape[1] + 1)[None, :, None]
    monkeypatch.setitem(sys.modules, "shap", types.SimpleNamespace(TreeExplainer=Explainer))


ML = Path(__file__).parents[2] / "ml"


@pytest.fixture(params=["stand-in", "sample training"])
def trained(request, tmp_path, monkeypatch, sample_models):
    if request.param == "stand-in":
        stand_ins(tmp_path, monkeypatch)
        out = tmp_path
    else:
        out = sample_models()
    return TestClient(create_app(Settings({"DUMMY_AUTH": "true", "MODEL_SOURCE": "trained", "MODEL_DIR": str(out)})))


@pytest.fixture(scope="module")
def sample_models(tmp_path_factory):
    done = {}

    def run():
        try:
            import shap  # noqa: F401
            import sklearn.ensemble  # noqa: F401
        except ImportError as e:
            pytest.skip(f"Training libraries cannot run here: {e}")
        if "out" not in done:
            done["out"] = train(tmp_path_factory.mktemp("models"))
        return done["out"]
    return run


def train(out):
    env = {**os.environ, "AGRINEX_OUT": str(out)}
    jobs = [subprocess.Popen([sys.executable, str(ML / s), "--sample"], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            for s in ("crop/train_crop.py", "crop/train_fertilizer.py", "watering/train_watering.py")]
    for j in jobs:
        text, _ = j.communicate(timeout=300)
        assert j.returncode == 0, text
    assert not list(ML.glob("*/REPORT*.md"))
    return out


@pytest.mark.parametrize("report", [None, {"N": 18, "P": 40, "K": 25, "pH": 6.4}])
def test_crops(trained, report):
    body = {"fieldId": "f", "season": "Maha", "lastCrop": "Potato", "readings": {"moisture": 50, "ph": 6.4, "airTemp": 24}, "soilReport": report}
    a = trained.post("/v1/recommend/crop", json=body).json()
    assert a["source"] == "trained" and len(a["results"]) == 3
    assert all(0 <= c["score"] <= 100 and c["reasons"] for c in a["results"])
    for c in a["results"]:
        assert c["source"] == ("trained" if c["crop"] in ("Green gram", "Beans", "Maize") else "rules")


def test_fertilizer(trained):
    a = trained.post("/v1/recommend/fertilizer", json={"crop": "Maize", "N": 10}).json()
    assert a["suggestedProduct"] and a["schedule"]


def test_watering(trained):
    ask = lambda m: trained.post("/v1/watering/advice", json={"crop": "Potato", "moisture": m}).json()["needsWater"]
    assert (ask(20), ask(75), ask(None)) == (True, False, None)


def test_missing_model_files_stop_the_start(tmp_path):
    with pytest.raises(RuntimeError, match="missing"):
        create_app(Settings({"DUMMY_AUTH": "true", "MODEL_SOURCE": "trained", "MODEL_DIR": str(tmp_path)}))


def test_reasons_only_name_measured_values(tmp_path, monkeypatch):
    stand_ins(tmp_path, monkeypatch)
    api = TestClient(create_app(Settings({"DUMMY_AUTH": "true", "MODEL_SOURCE": "trained", "MODEL_DIR": str(tmp_path)})))
    body = {"fieldId": "f", "season": "Maha", "lastCrop": "Potato", "readings": {"ph": 6.4}}
    beans = next(c for c in api.post("/v1/recommend/crop", json=body).json()["results"] if c["crop"] == "Beans")
    assert beans["reasons"] == ["Adds nitrogen after potato", "Your soil pH fits this crop"]


@pytest.mark.parametrize("out", [None, str(ML / "models")])
def test_sample_models_cannot_reach_the_real_folder(out):
    env = {k: v for k, v in os.environ.items() if k != "AGRINEX_OUT"} | ({"AGRINEX_OUT": out} if out else {})
    r = subprocess.run([sys.executable, str(ML / "crop/train_crop.py"), "--sample"], env=env, capture_output=True, text=True)
    assert r.returncode != 0 and "AGRINEX_OUT" in r.stderr + "AGRINEX_OUT" * ("Sample models must not" in r.stderr)


def test_sample_files_have_the_right_columns(tmp_path):
    code = """
import sys; sys.path[:0] = [r'{0}', r'{0}/crop', r'{0}/watering']
import common, train_crop as c, train_fertilizer as f, train_watering as w
for folder, cols in [(c.FOLDER, c.FULL + ['label']), (f.FOLDER, [*f.COLUMNS, f.TARGET]), (w.FOLDER, [*w.COLUMNS, w.TARGET])]:
    assert len(common.read_csv(folder, cols)) > 20
""".format(ML)
    r = subprocess.run([sys.executable, "-c", code, "--sample"], env={**os.environ, "AGRINEX_OUT": str(tmp_path)}, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
