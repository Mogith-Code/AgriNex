"""One interface per model, with two versions: rules (now) and trained (when the datasets arrive).

MODEL_SOURCE picks the version. Every answer says which one was used.
"""
from abc import ABC, abstractmethod

from .rules import Rule, match

# Names in the Indian Crop Recommendation dataset -> our names.
# The dataset has no potato, carrot, cabbage, leeks or tomato: those always use the rules.
LABELS = {"mungbean": "Green gram", "kidneybeans": "Beans", "maize": "Maize"}


class CropModel(ABC):
    source: str

    @abstractmethod
    def predict(self, rules: dict[str, Rule], values: dict) -> dict[str, dict]:
        """crop -> score (0-100), reasons, watch, source"""


class FertilizerModel(ABC):
    source: str

    @abstractmethod
    def predict(self, rule: Rule, values: dict) -> dict:
        """schedule and, if known, suggestedProduct"""


class WateringModel(ABC):
    source: str

    @abstractmethod
    def predict(self, rule: Rule, values: dict) -> bool | None:
        """True when the field needs water, None when it cannot be known"""


class RuleCrops(CropModel):
    source = "rules"

    def predict(self, rules, values):
        out = {}
        for rule in rules.values():
            score, good, watch = match(rule, values)
            out[rule.crop] = {"score": score, "reasons": good, "watch": watch, "source": "rules"}
        return out


class RuleFertilizer(FertilizerModel):
    source = "rules"

    def predict(self, rule, values):
        return {"schedule": rule.schedule(), "suggestedProduct": None}


class RuleWatering(WateringModel):
    source = "rules"

    def predict(self, rule, values):
        moisture = values.get("moisture")
        return None if moisture is None else moisture < rule.moisture[0]


# ---------- Trained versions ----------
# Each file is a dict: model, features, medians, classes (see ml/README.md).

READING_NAMES = {"temperature": "airTemp", "humidity": "humidity", "ph": "ph", "rainfall": "rainfall", "moisture": "moisture", "N": "N", "P": "P", "K": "K", "soil_temperature": "soilTemp"}
WORDS = {"temperature": "air temperature", "ph": "soil pH", "N": "soil nitrogen", "P": "soil phosphorus", "K": "soil potassium"}


def _load(folder, name):
    import joblib
    path = folder / name
    if not path.exists():
        raise RuntimeError(f"MODEL_SOURCE=trained but {path} is missing")
    return joblib.load(path)


def _row(bundle, values):
    import pandas as pd
    row = {f: values.get(READING_NAMES.get(f, f)) for f in bundle["features"]}
    return pd.DataFrame([{f: bundle["medians"].get(f) if v is None else v for f, v in row.items()}])


class TrainedCrops(CropModel):
    source = "trained"

    def __init__(self, folder):
        self.full, self.sensors = _load(folder, "crop_full.joblib"), _load(folder, "crop_sensors.joblib")
        self._explainers = {}

    def _why(self, bundle, row, values):
        """class index -> the measured values that spoke most for it (SHAP)."""
        import numpy as np
        import shap
        key = id(bundle)
        if key not in self._explainers:
            self._explainers[key] = shap.TreeExplainer(bundle["model"])
        weights = np.asarray(self._explainers[key].shap_values(row))
        if weights.shape[0] != 1:  # older layout: classes first
            weights = np.moveaxis(weights, 0, -1)
        measured = [i for i, f in enumerate(bundle["features"]) if values.get(READING_NAMES.get(f, f)) is not None]
        def reasons(c):
            best = sorted(measured, key=lambda i: -weights[0, i, c])[:2]
            return [f"Your {WORDS.get(bundle['features'][i], bundle['features'][i])} fits this crop" for i in best if weights[0, i, c] > 0]
        return reasons

    def predict(self, rules, values):
        out = RuleCrops().predict(rules, values)
        bundle = self.full if values.get("N") is not None else self.sensors
        row = _row(bundle, values)
        chance = bundle["model"].predict_proba(row)[0]
        why = self._why(bundle, row, values)
        for i, label in enumerate(bundle["classes"]):
            crop = LABELS.get(label)
            if crop not in out:
                continue
            # Relative to the best class, then averaged with the rule fit, so model crops
            # and rule crops can stand in one list. Check this again with the real data.
            relative = 100 * chance[i] / chance.max()
            old = out[crop]
            out[crop] = {**old, "score": round((old["score"] + relative) / 2), "reasons": why(i) or old["reasons"], "source": "trained"}
        return out


class TrainedFertilizer(FertilizerModel):
    """The dataset gives a product name but no amounts, so amounts stay from the rules."""
    source = "trained"

    def __init__(self, folder):
        self.bundle = _load(folder, "fertilizer.joblib")

    def predict(self, rule, values):
        row = _row(self.bundle, {**values, "crop": rule.crop})
        return {"schedule": rule.schedule(), "suggestedProduct": str(self.bundle["classes"][int(self.bundle["model"].predict(row)[0])])}


class TrainedWatering(WateringModel):
    source = "trained"

    def __init__(self, folder):
        self.bundle = _load(folder, "watering.joblib")

    def predict(self, rule, values):
        if values.get("moisture") is None:
            return None  # no trusted moisture reading, no watering advice
        return bool(self.bundle["model"].predict(_row(self.bundle, values))[0])


def load_models(settings):
    if settings.model_source == "trained":
        return TrainedCrops(settings.model_dir), TrainedFertilizer(settings.model_dir), TrainedWatering(settings.model_dir)
    return RuleCrops(), RuleFertilizer(), RuleWatering()
