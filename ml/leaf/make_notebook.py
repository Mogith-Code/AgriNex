"""Writes AgriNex_Leaf_Doctor.ipynb. The scripts are copied inside, so Colab needs only that one file.
Run it again after a change in the scripts:  python ml/leaf/make_notebook.py
"""
import json
from pathlib import Path

HERE = Path(__file__).parent
FILE = HERE / "AgriNex_Leaf_Doctor.ipynb"
SCRIPTS = {"common.py": HERE.parent / "common.py", **{f"leaf/{n}": HERE / n for n in ("classes.py", "prepare_leaf.py", "train_leaf.py")}}

CONNECT = '''import os
from pathlib import Path
from google.colab import drive

drive.mount("/content/drive")
DATA = Path("/content/drive/MyDrive/AgriNex/datasets")
RUN = Path("/content/drive/MyDrive/AgriNex/leaf-doctor")
os.environ.update(AGRINEX_DATA=str(DATA), AGRINEX_WORK=str(RUN), AGRINEX_LOCAL="/content/zips", AGRINEX_OUT=str(RUN / "result"))
RUN.mkdir(parents=True, exist_ok=True)
Path("/content/ml/leaf").mkdir(parents=True, exist_ok=True)
for name, size in {"leafnet.zip": 11758675755, "potato-disease.zip": 505526509}.items():
    f = next(iter(DATA.rglob(name)), None)
    if (RUN / "leaf_photos.zip").exists():
        print("The photos are already prepared.")
        break
    print(name, "OK" if f and f.stat().st_size == size else "NOT READY: upload is missing or not complete")'''


def cells():
    def text(s): return {"cell_type": "markdown", "metadata": {}, "source": s.splitlines(True)}
    def code(s): return {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": s.splitlines(True)}
    return [
        text("# AgriNex Leaf Doctor training\nRun the cells from top to bottom. If Colab stops, open this notebook again and run all cells again: it continues from the last saved round."),
        text("## 1. Connect Google Drive and check the files\nBoth files must say OK."), code(CONNECT),
        text("## 2. Load the training code"), *[code(f"%%writefile /content/ml/{n}\n{p.read_text(encoding='utf8')}") for n, p in SCRIPTS.items()],
        text("## 3. Quick test of the code\nUses made-up pictures. It must end with \"the code works\"."), code('!rm -rf /content/sample\n!AGRINEX_OUT=/content/sample python /content/ml/leaf/train_leaf.py --sample\nassert Path("/content/sample/leaf_doctor.tflite").exists(), "The quick test failed. Send the message above."'),
        text("## 4. Prepare the photos (no GPU needed)\nMakes one small file in Drive. This is done only once."), code('!python /content/ml/leaf/prepare_leaf.py\nassert (RUN / "leaf_photos.zip").exists(), "The photos are not ready. Send the message above."'),
        text("## 5. Train (GPU needed)\nIf it says \"No GPU\": Runtime > Change runtime type > GPU, then run all cells again."), code("!python /content/ml/leaf/train_leaf.py"),
        text("## 6. Finished\nThe result is in Google Drive: `AgriNex/leaf-doctor/result/` (`leaf_doctor.tflite`, `labels.txt`, `REPORT.md`)."),
    ]


def notebook():
    return json.dumps({"nbformat": 4, "nbformat_minor": 0, "metadata": {"kernelspec": {"name": "python3", "display_name": "Python 3"}, "colab": {"provenance": []}}, "cells": cells()}, indent=1, ensure_ascii=False) + "\n"


if __name__ == "__main__":
    FILE.write_text(notebook(), encoding="utf8", newline="\n")
    print("Wrote", FILE)
