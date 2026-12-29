"""Step 2 of Leaf Doctor: trains on leaf_photos.zip. Writes leaf_doctor.tflite, labels.txt and a report.

Run it in Colab with a GPU (AgriNex_Leaf_Doctor.ipynb does all steps). Progress is saved after every
round in AGRINEX_WORK, so a stopped run continues when you start it again.

  python ml/leaf/train_leaf.py --sample   made-up pictures, only tests the code
"""
import json
import os
import random
import shutil
import sys
import tempfile
import zipfile
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path

sys.path[:0] = [str(Path(__file__).parents[1]), str(Path(__file__).parent)]
from classes import plant_of  # noqa: E402
from common import OUT_DIR, SAMPLE, SEED  # noqa: E402

SIZE, BATCH = 224, 64
MIN_IMAGES = 20 if SAMPLE else 100  # a class with fewer pictures is left out
STAGES = ((1e-3, 1), (5e-5, 1)) if SAMPLE else ((1e-3, 5), (5e-5, 15))  # new top layer first, then all layers
PATIENCE = 3
SURE = .6  # the app's limit


def split(found):
    """70 % training, 15 % validation, 15 % test, for every label."""
    parts = ([], [], [])
    for i, files in enumerate(found.values()):
        files = sorted(files)
        random.Random(SEED).shuffle(files)
        a, b = int(len(files) * .7), int(len(files) * .85)
        for part, some in zip(parts, (files[:a], files[a:b], files[b:])):
            part += [(str(f), i) for f in some]
    return parts


def dataset(tf, items, training=False):
    paths, labels = zip(*items)

    def load(path, label):
        p = tf.image.decode_jpeg(tf.io.read_file(path), channels=3)
        p = tf.image.resize(p, (SIZE, SIZE), method="area")
        p.set_shape((SIZE, SIZE, 3))
        return p, label

    def field_photo(p, label):
        """Phone photos in a field: size, light, colour, blur and noise change."""
        side = tf.random.uniform([], int(SIZE * .7), SIZE + 1, tf.int32)
        p = tf.image.resize(tf.image.random_crop(p, (side, side, 3)), (SIZE, SIZE))
        p = tf.image.random_flip_up_down(tf.image.random_flip_left_right(p))
        p = tf.image.rot90(p, tf.random.uniform([], 0, 4, tf.int32))
        p = tf.image.random_brightness(p, 40)
        p = tf.image.random_contrast(p, .7, 1.3)
        p = tf.image.random_saturation(tf.clip_by_value(p, 0, 255) / 255, .7, 1.3) * 255
        if tf.random.uniform([]) < .3:
            few = tf.random.uniform([], 80, 180, tf.int32)
            p = tf.image.resize(tf.image.resize(p, (few, few), method="area"), (SIZE, SIZE))
        if tf.random.uniform([]) < .5:
            p += tf.random.normal((SIZE, SIZE, 3), stddev=tf.random.uniform([], 0, 25))
        p.set_shape((SIZE, SIZE, 3))
        return tf.clip_by_value(p, 0, 255), label

    d = tf.data.Dataset.from_tensor_slices((list(paths), list(labels)))
    if training:
        d = d.shuffle(len(items))
    d = d.map(load, tf.data.AUTOTUNE)
    if training:
        d = d.map(field_photo, tf.data.AUTOTUNE)
    return d.batch(BATCH).prefetch(tf.data.AUTOTUNE)


class Progress:
    """Keeps the last and the best model, and where the training was."""

    def __init__(self, folder, names):
        self.folder, self.file = folder, folder / "progress.json"
        folder.mkdir(parents=True, exist_ok=True)
        new = {"names": names, "stage": 0, "round": 0, "best": None, "bad": 0}
        self.at = json.loads(self.file.read_text()) if self.file.exists() else new
        if self.at["names"] != names:
            sys.exit(f"{folder} is from other classes. Delete that folder to start again.")

    @property
    def started(self):
        return self.at["stage"] > 0 or self.at["round"] > 0

    def keep(self, model, name):
        """Written next to the old file first: a stop in the middle leaves the old one."""
        with tempfile.TemporaryDirectory() as t:
            model.save(f"{t}/m.keras")
            shutil.copyfile(f"{t}/m.keras", self.folder / f"{name}.part")
        (self.folder / f"{name}.part").replace(self.folder / f"{name}.keras")

    def write(self, **now):
        self.at.update(now)
        part = self.folder / "progress.part"
        part.write_text(json.dumps(self.at))
        part.replace(self.file)


def new_model(tf, classes):
    keras = tf.keras
    base = keras.applications.MobileNetV3Large((SIZE, SIZE, 3), include_top=False, weights=None if SAMPLE else "imagenet", pooling="avg", include_preprocessing=True)
    base.trainable = False
    x = keras.Input((SIZE, SIZE, 3))  # plain 0-255 values
    y = keras.layers.Dense(classes, activation="softmax")(keras.layers.Dropout(.3)(base(x, training=False)))
    return keras.Model(x, y)


def train(tf, parts, names, folder):
    keras, at = tf.keras, Progress(folder, names)
    model = keras.models.load_model(folder / "last.keras") if at.started else new_model(tf, len(names))
    count = Counter(i for _, i in parts[0])
    weight = {i: len(parts[0]) / (len(names) * n) for i, n in count.items()}
    fit, check = dataset(tf, parts[0], True), dataset(tf, parts[1])
    for stage in range(at.at["stage"], len(STAGES)):
        rate, rounds = STAGES[stage]
        if at.at["round"] == 0:
            if stage:
                model = keras.models.load_model(folder / "best.keras")
            for layer in model.layers:
                layer.trainable = stage > 0 or isinstance(layer, keras.layers.Dense)  # the batch statistics stay, because of training=False
            model.compile(optimizer=keras.optimizers.Adam(rate), loss="sparse_categorical_crossentropy", metrics=["accuracy"])
        while at.at["round"] < rounds and at.at["bad"] < PATIENCE:
            print(f"Part {stage + 1} of {len(STAGES)}, round {at.at['round'] + 1} of at most {rounds}", flush=True)
            loss = model.fit(fit, validation_data=check, epochs=1, class_weight=weight, verbose=2).history["val_loss"][0]
            better = at.at["best"] is None or loss < at.at["best"]
            if better:
                at.keep(model, "best")
            at.keep(model, "last")
            at.write(round=at.at["round"] + 1, best=loss if better else at.at["best"], bad=0 if better else at.at["bad"] + 1)
        at.write(stage=stage + 1, round=0, bad=0)
    return keras.models.load_model(folder / "best.keras")


def export(tf, model):
    """Half-size numbers (float16). int8 is smaller, but on 29 December 2026 it took the accuracy from 93% to 64%."""
    c = tf.lite.TFLiteConverter.from_keras_model(model)
    c.optimizations = [tf.lite.Optimize.DEFAULT]
    c.target_spec.supported_types = [tf.float16]
    return c.convert()


def run_file(tf, file, items):
    """The answers of the exported file itself, not of the big model before export."""
    import numpy as np
    try:
        Interpreter = tf.lite.Interpreter
    except AttributeError:  # newer TensorFlow moved it
        from ai_edge_litert.interpreter import Interpreter
    net = Interpreter(model_content=file)
    net.allocate_tensors()
    into, out = net.get_input_details()[0], net.get_output_details()[0]
    scores = []
    for p, _ in dataset(tf, items).unbatch().batch(1):
        net.set_tensor(into["index"], np.round(p.numpy()).astype(np.float32))  # whole numbers, as in the app
        net.invoke()
        scores.append(net.get_tensor(out["index"])[0].astype(float))
    return np.array(scores)


def measure(scores, real, names):
    """The farmer says which plant it is, so only that plant's classes are compared.
    A plant with one class is always "right", so it does not count."""
    import numpy as np
    real, scores = np.asarray(real), np.asarray(scores)
    plants = np.array([plant_of(n) for n in names])
    useful = np.array([(plants == p).sum() > 1 for p in plants])
    scores, real = scores[useful[real]], real[useful[real]]
    same = plants[real][:, None] == plants[None, :]
    chosen = np.where(same, scores, -1)
    guess, share = chosen.argmax(1), np.where(same, scores, 0).sum(1)
    sure = (share >= .5) & (chosen.max(1) / np.maximum(share, 1e-9) >= SURE)
    n = len(names)
    matrix = np.zeros((n, n), int)
    np.add.at(matrix, (real, guess), 1)
    f1 = [2 * matrix[i, i] / max(1, matrix[i].sum() + matrix[:, i].sum()) for i in range(n)]
    ok = guess == real

    def numbers(rows):
        shown = rows & sure
        return {"photos": int(rows.sum()), "accuracy": float(ok[rows].mean()), "shown": float(sure[rows].mean()), "shown_right": float(ok[shown].mean()) if shown.any() else 0.0}
    return {"all": numbers(np.ones(len(real), bool)), "without_plant": float((scores.argmax(1) == real).mean()), "f1": float(np.mean([f1[i] for i in range(n) if useful[i]])),
            "plants": {str(p): {**numbers(plants[real] == p), "f1": float(np.mean([f1[i] for i in range(n) if plants[i] == p]))} for p in sorted(set(plants[useful]))},
            "classes": {names[i]: {"photos": int(matrix[i].sum()), "f1": f1[i],
                                   "mixed_with": names[int(np.argmax(np.where(np.arange(n) == i, -1, matrix[i])))] if matrix[i].sum() > matrix[i, i] else ""} for i in range(n) if useful[i]},
            "alone": sorted(set(plants[~useful])), "no_healthy": sorted(p for p in set(plants) if f"{p}__healthy" not in names)}


def write_report(path, r, big, sizes):
    """Only measured numbers go in here."""
    a = r["all"]
    text = ["# Leaf Doctor", "", f"Trained on {date.today():%d %B %Y}. Datasets: LeafNet, DOI 10.21227/epxf-hr31, and Potato Disease Classification, DOI 10.21227/n3ce-a694.", "",
            f"Model: MobileNetV3 Large, float16. Photos: {sizes[0]} for training, {sizes[1]} for checking, {sizes[2]} for the test.", "",
            "| Exported phone model, unseen photos | |", "|---|---|", f"| Accuracy, plant chosen first | {a['accuracy']:.3f} |", f"| F1 (macro) | {r['f1']:.3f} |",
            f"| Accuracy without choosing the plant | {r['without_plant']:.3f} |", f"| Accuracy before export | {big['all']['accuracy']:.3f} |",
            f"| Photos with a sure answer (60% or more) | {a['shown']:.3f} |", f"| Right, when sure | {a['shown_right']:.3f} |", "",
            "## Each plant", "", "| Plant | Test photos | Accuracy | F1 | Sure answers | Right, when sure |", "|---|---|---|---|---|---|",
            *[f"| {p} | {v['photos']} | {v['accuracy']:.3f} | {v['f1']:.3f} | {v['shown']:.3f} | {v['shown_right']:.3f} |" for p, v in r["plants"].items()], "",
            "## Each class", "", "| Class | Test photos | F1 | Most often mixed with |", "|---|---|---|---|",
            *[f"| {c} | {v['photos']} | {v['f1']:.3f} | {v['mixed_with']} |" for c, v in r["classes"].items()], "",
            "## Limits", "", *[f"- {p} has only one class with enough photos. The app must not offer it." for p in r["alone"]],
            *[f"- {p} has no healthy class, so every leaf would be called ill. The app must not offer it." for p in r["no_healthy"]],
            "- Exact copies were removed, but photos of the same leaf can still be in training and in the test. Real field photos can give lower numbers.",
            "- Many photos have a plain background. Test with real photos from Sri Lankan fields.",
            "- The model always chooses one of its classes, also for a photo that is not a leaf.", ""]
    path.write_text("\n".join(text), encoding="utf8")


def make_sample(folder):
    """Made-up colour pictures. SAMPLE - not real data."""
    import numpy as np
    import tensorflow as tf
    rng = np.random.default_rng(SEED)
    for name, colour in (("potato__healthy", (60, 160, 50)), ("potato__early_blight", (150, 120, 40)), ("tomato__healthy", (40, 90, 160)), ("tomato__late_blight", (80, 60, 40))):
        (folder / name).mkdir(parents=True)
        for i in range(30):
            p = np.clip(rng.normal(colour, 25, (256, 256, 3)), 0, 255).astype(np.uint8)
            (folder / name / f"{i:04d}.jpg").write_bytes(tf.io.encode_jpeg(p).numpy())


def main():
    import tensorflow as tf
    tf.keras.utils.set_random_seed(SEED)
    work = Path(tempfile.mkdtemp()) if SAMPLE else Path(os.environ.get("AGRINEX_WORK", "."))
    saved = work / "progress/progress.json"
    trained = saved.exists() and json.loads(saved.read_text())["stage"] == len(STAGES)
    if trained:
        print("The training is already finished. Only the phone file is made again.", flush=True)
    if not SAMPLE and not trained and not tf.config.list_physical_devices("GPU"):
        sys.exit("No GPU. In Colab: Runtime > Change runtime type > GPU, then run the cells again from the top.")
    photos = Path(tempfile.mkdtemp())
    if SAMPLE:
        make_sample(photos)
    else:
        with zipfile.ZipFile(work / "leaf_photos.zip") as z:
            z.extractall(photos)
    found = defaultdict(list)
    for f in sorted(photos.glob("*/*.jpg")):
        found[f.parent.name].append(f)
    found = {k: v for k, v in found.items() if len(v) >= MIN_IMAGES}
    names, parts = list(found), split(found)
    print(f"{len(names)} classes, {[len(p) for p in parts]} photos for training, checking and the test", flush=True)
    model = train(tf, parts, names, work / "progress")
    real = [i for _, i in parts[2]]
    big = measure(model.predict(dataset(tf, parts[2]), verbose=0), real, names)
    print("Making the phone file and testing it", flush=True)
    file = export(tf, model)
    result = measure(run_file(tf, file, parts[2]), real, names)
    lost = big["all"]["accuracy"] - result["all"]["accuracy"]
    if not SAMPLE and lost > .02:
        sys.exit(f"The phone file is {lost:.0%} worse than the trained model. Nothing was saved.")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / "leaf_doctor.tflite").write_bytes(file)
    (OUT_DIR / "labels.txt").write_text("\n".join(names) + "\n", encoding="utf8")
    print(f"Saved leaf_doctor.tflite ({len(file) / 1e6:.1f} MB) and labels.txt to {OUT_DIR}")
    if SAMPLE:
        print("SAMPLE run: the code works. The numbers mean nothing, no report written.")
    else:
        write_report(OUT_DIR / "REPORT.md", result, big, [len(p) for p in parts])
        print((OUT_DIR / "REPORT.md").read_text(encoding="utf8"))


if __name__ == "__main__":
    main()
