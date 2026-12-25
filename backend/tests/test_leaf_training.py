"""The parts of ml/leaf/train_leaf.py that work without TensorFlow."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).parents[2]
sys.path[:0] = [str(ROOT / "ml"), str(ROOT / "ml/leaf")]
import train_leaf as t  # noqa: E402


def test_folders_become_labels():
    assert t.label_of("potato-disease", "Early_Blight") == "potato_early_blight"
    assert t.label_of("leafnet", "Potato___Late_blight") == "potato_late_blight"
    assert t.label_of("leafnet", "Tomato___Late_blight") is None
    assert t.label_of("leafnet", "Healthy") is None


def test_the_app_knows_every_label():
    app = (ROOT / "app/lib/services/leaf_model.dart").read_text(encoding="utf8")
    assert set(t.ALIASES.values()) <= set(re.findall(r"^  '(\w+)': \(", app, re.M))


def test_split_keeps_copies_together(tmp_path, monkeypatch):
    monkeypatch.setattr(t, "MIN_IMAGES", 5)
    for name in ("Healthy", "Virus", "Nematode"):
        (tmp_path / "potato-disease" / name).mkdir(parents=True)
        for i in range(40):  # every picture is there twice
            (tmp_path / "potato-disease" / name / f"{i}.jpg").write_bytes(f"{name}{i % 20}".encode())
    found = t.find_pictures(tmp_path)
    assert {k: len(v) for k, v in found.items()} == {"healthy": 20, "virus": 20}
    parts = t.split(found)
    assert [len(p) for p in parts] == [28, 6, 6]
    files = [f for p in parts for f, _ in p]
    assert len(files) == len(set(files))
