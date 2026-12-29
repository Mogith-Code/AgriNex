"""Shared by all training scripts. DATA_DIR is the one path setting."""
import os
import sys
from datetime import date
from pathlib import Path

ML = Path(__file__).parent
# Local:  ml/data        Colab:  /content/drive/MyDrive/AgriNex/datasets
DATA_DIR = Path(os.environ.get("AGRINEX_DATA", ML / "data"))
OUT_DIR = Path(os.environ.get("AGRINEX_OUT", ML / "models"))
# Smoke test: made-up rows from ml/samples. Never writes to ml/models or REPORT.md.
SAMPLE = "--sample" in sys.argv
if SAMPLE:
    if "AGRINEX_OUT" not in os.environ:
        sys.exit("Set AGRINEX_OUT to a temporary folder when you use --sample")
    if OUT_DIR.resolve() == (ML / "models").resolve():
        sys.exit("Sample models must not go to ml/models")

SEED = 42


def read_csv(folder, columns):
    """Reads every CSV in a dataset folder and checks its columns."""
    import pandas as pd
    files = [ML / "samples" / f"{folder}.csv"] if SAMPLE else sorted((DATA_DIR / folder).glob("**/*.csv"))
    if not files:
        sys.exit(f"No CSV files in {DATA_DIR / folder}. Add the dataset first.")
    data = pd.concat([pd.read_csv(f, comment="#" if SAMPLE else None) for f in files], ignore_index=True)
    data.columns = [c.strip() for c in data.columns]
    missing = [c for c in columns if c not in data.columns]
    if missing:
        sys.exit(f"{folder}: columns {missing} not found. The file has {list(data.columns)}. Change the names at the top of the script.")
    before = len(data)
    data = data[columns].drop_duplicates().dropna()
    print(f"{folder}: {before} rows, {len(data)} after removing copies and empty rows")
    return data


def tree_models(classes):
    from lightgbm import LGBMClassifier
    from sklearn.ensemble import RandomForestClassifier
    from xgboost import XGBClassifier
    return {
        "Random Forest": RandomForestClassifier(300, random_state=SEED, class_weight="balanced"),
        "XGBoost": XGBClassifier(n_estimators=300, max_depth=5, learning_rate=0.1, random_state=SEED),
        "LightGBM": LGBMClassifier(n_estimators=300, random_state=SEED, verbose=-1),
    }


def train_best(x, y, classes, models=None):
    """Chooses by cross-validation on the training part only, then tests once on unseen rows."""
    from sklearn.metrics import accuracy_score, confusion_matrix, f1_score
    from sklearn.model_selection import StratifiedKFold, cross_val_score, train_test_split
    x1, x2, y1, y2 = train_test_split(x, y, test_size=0.2, stratify=y, random_state=SEED)
    folds = StratifiedKFold(3 if SAMPLE else 5, shuffle=True, random_state=SEED)
    models = models or tree_models(classes)
    scores = {name: cross_val_score(m, x1, y1, cv=folds, scoring="f1_macro").mean() for name, m in models.items()}
    best = max(scores, key=scores.get)
    model = models[best].fit(x1, y1)
    guess = model.predict(x2)
    return model, {
        "name": best, "cv": scores, "train_rows": len(x1), "test_rows": len(x2), "classes": list(classes),
        "accuracy": accuracy_score(y2, guess), "f1": f1_score(y2, guess, average="macro"),
        "matrix": confusion_matrix(y2, guess, labels=range(len(classes))),
    }


def save(name, model, x, classes):
    """The format the backend loads."""
    import joblib
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    medians = {c: float(x[c].median()) for c in x.columns if x[c].dtype.kind in "fi"}
    joblib.dump({"model": model, "features": list(x.columns), "medians": medians, "classes": [str(c) for c in classes]}, OUT_DIR / f"{name}.joblib")
    print("Saved", OUT_DIR / f"{name}.joblib")


def report(path, title, dataset, results, notes):
    """Only measured numbers go in here. Not written for sample rows."""
    text = [f"# {title}", "", f"Trained on {date.today():%d %B %Y}. Dataset: {dataset}.", ""]
    for name, r in results.items():
        text += [f"## {name}", "", f"Best model: **{r['name']}**. Rows: {r['train_rows']} for training, {r['test_rows']} for the test.", "",
                 "| Test on unseen rows | |", "|---|---|", f"| Accuracy | {r['accuracy']:.3f} |", f"| F1 (macro) | {r['f1']:.3f} |", "",
                 *(["| Model | F1 in cross-validation |", "|---|---|", *[f"| {n} | {s:.3f} |" for n, s in r["cv"].items()], ""] if r["cv"] else []),
                 "Confusion matrix (rows: real, columns: predicted)", "",
                 "| |" + "|".join(r["classes"]) + "|", "|---" * (len(r["classes"]) + 1) + "|",
                 *["|" + c + "|" + "|".join(map(str, row)) + "|" for c, row in zip(r["classes"], r["matrix"])], ""]
    text += ["## Limits", "", *[f"- {n}" for n in notes], ""]
    if SAMPLE:
        print("SAMPLE run: the numbers mean nothing, no report written.")
    else:
        path.write_text("\n".join(text), encoding="utf8")
        print("Wrote", path)
