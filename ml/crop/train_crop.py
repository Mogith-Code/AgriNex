"""Crop recommendation. Writes crop_full.joblib and crop_sensors.joblib."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))
from common import read_csv, report, save, train_best  # noqa: E402

FOLDER = "crop-recommendation"
FULL = ["N", "P", "K", "temperature", "humidity", "ph", "rainfall"]
# The brief also lists soil moisture here, but this dataset has no moisture column.
SENSORS = ["temperature", "humidity", "ph", "rainfall"]


def main():
    from sklearn.preprocessing import LabelEncoder
    data = read_csv(FOLDER, FULL + ["label"])
    data["label"] = data["label"].str.strip().str.lower().str.replace(" ", "")
    data = data[data["ph"].between(3, 10) & data["humidity"].between(0, 100) & (data[["N", "P", "K", "rainfall"]] >= 0).all(axis=1)]
    names = LabelEncoder().fit(data["label"])
    y, results = names.transform(data["label"]), {}
    for file, title, columns in [("crop_full", "With N, P, K", FULL), ("crop_sensors", "Sensors only", SENSORS)]:
        x = data[columns].astype(float)
        model, results[title] = train_best(x, y, names.classes_)
        save(file, model, x, names.classes_)
    report(Path(__file__).with_name("REPORT.md"), "Crop recommendation", "Crop Recommendation, DOI 10.21227/12nr-fe03", results, [
        "The data is from India, not Sri Lanka.",
        "It has no potato, carrot, cabbage, leeks or tomato. Those crops use the rules in backend/app/crop_rules.json.",
        "It has no soil moisture, so the sensors-only model does not use moisture.",
        "Check that N, P, K and rainfall have the same units as the app (kg/ha and mm) before use.",
    ])


if __name__ == "__main__":
    main()
