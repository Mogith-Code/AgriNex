"""The parts of ml/leaf that work without TensorFlow."""
import ast
import io
import re
import sys
import zipfile
from pathlib import Path

import pytest

ROOT = Path(__file__).parents[2]
sys.path[:0] = [str(ROOT / "ml"), str(ROOT / "ml/leaf")]
import classes  # noqa: E402
import make_notebook  # noqa: E402
import prepare_leaf as p  # noqa: E402
import train_leaf as t  # noqa: E402


def test_every_label_has_a_plant_and_a_disease():
    labels = {label for folders in classes.FOLDERS.values() for label in folders.values()}
    assert all(re.fullmatch(r"[a-z]+(_[a-z]+)*__[a-z]+(_[a-z]+)*", label) for label in labels)
    plants = {classes.plant_of(label) for label in labels}
    assert {"potato", "tomato", "maize", "rice", "tea"} <= plants
    for plant in plants:  # each plant can be healthy or ill
        mine = {label for label in labels if classes.plant_of(label) == plant}
        assert f"{plant}__healthy" in mine and len(mine) > 1


def photos(folder, monkeypatch):
    monkeypatch.setattr(p, "FOLDERS", {"leafnet": {"Tea Healthy": "tea__healthy", "Tea red scab": "tea__red_scab"}})
    monkeypatch.setattr(p, "small", lambda data: b"small " + data)
    with zipfile.ZipFile(folder / "leafnet.zip", "w") as z:
        for name in ("Tea Healthy", "Tea red scab", "Apple"):
            for i in range(200):  # every picture is there twice
                z.writestr(f"dataset/{name}/{i}.jpg", f"{name}{i % 100}")


def test_prepare_uses_copies_once_and_stops_at_the_cap(tmp_path, monkeypatch):
    photos(tmp_path, monkeypatch)
    assert p.prepare(tmp_path, tmp_path / "all.zip") == {"tea__healthy": 100, "tea__red_scab": 100}
    z = zipfile.ZipFile(tmp_path / "all.zip")
    assert len({z.read(n) for n in z.namelist()}) == len(z.namelist()) == 200
    assert p.prepare(tmp_path, tmp_path / "few.zip", 70) == {"tea__healthy": 70, "tea__red_scab": 70}


def test_an_incomplete_upload_stops(tmp_path, monkeypatch):
    photos(tmp_path, monkeypatch)
    p.FOLDERS["leafnet"]["Tea leaf blight"] = "tea__leaf_blight"
    with pytest.raises(SystemExit, match="Tea leaf blight"):
        p.prepare(tmp_path, tmp_path / "x.zip")
    assert not (tmp_path / "x.zip").exists()


def test_small_keeps_the_middle_square():
    Image = pytest.importorskip("PIL.Image")
    picture = Image.new("RGB", (900, 300), "red")
    picture.paste("green", (300, 0, 600, 300))
    data = io.BytesIO()
    picture.save(data, "PNG")
    out = Image.open(io.BytesIO(p.small(data.getvalue())))
    assert out.size == (256, 256) and out.getpixel((5, 128))[0] < 20


def test_split_has_every_photo_once():
    parts = t.split({"a": [f"a{i}" for i in range(20)], "b": [f"b{i}" for i in range(20)]})
    assert [len(x) for x in parts] == [28, 6, 6]
    assert len({f for x in parts for f, _ in x}) == 40


def test_measure_compares_only_the_chosen_plant():
    import numpy as np
    names = ["potato__healthy", "potato__late_blight", "tea__healthy", "tomato__healthy", "tomato__late_blight"]
    scores = np.array([[.1, .4, 0, 0, .5], [.7, .2, 0, 0, .1], [0, .1, 0, 0, .9], [.1, .1, 0, 0, .8], [0, 0, 1, 0, 0]])
    r = t.measure(scores, [1, 0, 4, 0, 2], names)
    assert r["without_plant"] == .5 and r["all"]["accuracy"] == 1.0  # the first is right once the plant is known
    assert r["all"]["shown"] == .75  # the last potato looks like another plant: not sure
    assert r["plants"]["tomato"]["photos"] == 1
    assert r["alone"] == ["tea"] and "tea" not in r["plants"] and r["all"]["photos"] == 4  # one class proves nothing


def test_the_report_can_be_written(tmp_path):
    names = ["coffee__phoma", "potato__healthy", "potato__late_blight", "tea__healthy"]
    r = t.measure([[0, .9, .1, 0], [0, .8, .2, 0], [0, 0, 0, 1]], [1, 2, 3], names)
    t.write_report(tmp_path / "R.md", r, r, (1, 1, 3))
    text = (tmp_path / "R.md").read_text(encoding="utf8")
    assert "| potato | 2 | 0.500 |" in text and "tea has only one class" in text and "coffee has no healthy class" in text


def test_progress_continues(tmp_path):
    t.Progress(tmp_path, ["a"]).write(stage=1, round=2)
    again = t.Progress(tmp_path, ["a"])
    assert again.started and again.at["round"] == 2
    with pytest.raises(SystemExit):
        t.Progress(tmp_path, ["b"])


def test_the_notebook_has_the_newest_code():
    assert make_notebook.FILE.read_text(encoding="utf8") == make_notebook.notebook(), "Run python ml/leaf/make_notebook.py"
    ast.parse(make_notebook.CONNECT)


def test_compile_names_its_settings():
    """Keras 3 has loss_weights where Keras 2 had metrics, so nothing is given by position."""
    tree = ast.parse(Path(t.__file__).read_text(encoding="utf8"))
    calls = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and getattr(n.func, "attr", "") == "compile"]
    assert calls and all(not c.args and {k.arg for k in c.keywords} == {"optimizer", "loss", "metrics"} for c in calls)
