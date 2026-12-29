"""Fertilizer product. Writes fertilizer.joblib."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))
from common import read_csv, report, save, train_best, tree_models  # noqa: E402

FOLDER = "fertilizer-recommendation"
# Column in the dataset -> name the backend uses
COLUMNS = {"Temperature": "temperature", "Humidity": "humidity", "Moisture": "moisture", "Soil Type": "soilType", "Crop Type": "crop", "Nitrogen": "N", "Potassium": "K", "Phosphorous": "P"}
TARGET = "Fertilizer Name"
WORDS = ["soilType", "crop"]


def main():
    from sklearn.compose import make_column_transformer
    from sklearn.pipeline import make_pipeline
    from sklearn.preprocessing import LabelEncoder, OneHotEncoder
    data = read_csv(FOLDER, [*COLUMNS, TARGET]).rename(columns=COLUMNS)
    names = LabelEncoder().fit(data[TARGET])
    x = data[list(COLUMNS.values())].copy()
    numbers = [c for c in x.columns if c not in WORDS]
    x[numbers] = x[numbers].astype(float)

    def with_words(model):  # unknown soil or crop names are allowed
        return make_pipeline(make_column_transformer((OneHotEncoder(handle_unknown="ignore", sparse_output=False), WORDS), remainder="passthrough", verbose_feature_names_out=False), model)

    models = {n: with_words(m) for n, m in tree_models(names.classes_).items()}
    model, result = train_best(x, names.transform(data[TARGET]), names.classes_, models)
    save("fertilizer", model, x, names.classes_)
    report(Path(__file__).with_name("REPORT-fertilizer.md"), "Fertilizer product", "Soil Fertility Data for Fertilizer Recommendation, DOI 10.21227/dbq2-5125", {"Product": result}, [
        "It gives a product name, not an amount. Amounts come from the Department of Agriculture tables.",
        "Its crops and soils are not all found in Sri Lanka.",
    ])


if __name__ == "__main__":
    main()
