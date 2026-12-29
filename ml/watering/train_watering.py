"""Needs water or not. Writes watering.joblib. The device keeps its own safety rules."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))
from common import SEED, read_csv, report, save, train_best  # noqa: E402

FOLDER = "aquaintel-telemetry"
# Not confirmed: change the left side when the real file arrives.
COLUMNS = {"soil_moisture": "moisture", "temperature": "soil_temperature"}
TARGET = "irrigation"
YES = {"1", "1.0", "true", "yes", "on"}


def main():
    from sklearn.ensemble import RandomForestClassifier
    data = read_csv(FOLDER, [*COLUMNS, TARGET]).rename(columns=COLUMNS)
    y = data[TARGET].astype(str).str.strip().str.lower().isin(YES).astype(int).to_numpy()
    x = data[list(COLUMNS.values())].astype(float)
    if not (0 <= x["moisture"].min() and 1 < x["moisture"].max() <= 100):
        sys.exit("Moisture is not in percent. Convert it first.")
    model, result = train_best(x, y, ["no", "yes"], {"Random Forest": RandomForestClassifier(300, random_state=SEED, class_weight="balanced")})
    save("watering", model, x, ["no", "yes"])
    wet, dry = x["moisture"][y == 0].median(), x["moisture"][y == 1].median()
    report(Path(__file__).with_name("REPORT.md"), "Watering", "AquaIntel IoT telemetry, DOI 10.21227/tt8w-qh19", {"Needs water": result}, [
        f"Middle moisture when watering was needed: {dry:.0f}%, not needed: {wet:.0f}%. Compare with the 40-60% target.",
        "If the label was made from a moisture limit, a high score only shows that the model found that limit.",
        "Rows close in time are alike, so the score on a new field can be lower.",
    ])


if __name__ == "__main__":
    main()
