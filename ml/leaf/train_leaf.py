"""Leaf Doctor. Writes leaf_doctor.tflite and labels.txt. Run it in Colab with a GPU.

  pip install tensorflow
  python ml/leaf/train_leaf.py            real datasets
  python ml/leaf/train_leaf.py --sample   made-up pictures, only tests the code
"""
import hashlib
import random
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))
from common import DATA_DIR, OUT_DIR, SAMPLE, SEED, report  # noqa: E402

FOLDERS = ["potato-disease", "leafnet"]
SIZE, BATCH = 224, 32
MIN_IMAGES = 20 if SAMPLE else 100  # a class with fewer pictures is left out
EPOCHS = (1, 1) if SAMPLE else (12, 12)  # new top layer first, then fine tuning
PICTURES = {".jpg", ".jpeg", ".png"}

# Folder name (lower case, only letters) -> label. The app knows these labels (leaf_model.dart).
# LeafNet folders count only when the name says potato, so other crops do not mix in.
ALIASES = {
    "earlyblight": "potato_early_blight", "potatoearlyblight": "potato_early_blight",
    "lateblight": "potato_late_blight", "potatolateblight": "potato_late_blight", "phytophthora": "potato_late_blight", "phytopthora": "potato_late_blight",
    "healthy": "healthy", "potatohealthy": "healthy", "healthypotato": "healthy",
    "fungi": "fungi", "potatofungi": "fungi", "pest": "pest", "potatopest": "pest", "virus": "virus", "potatovirus": "virus",
    "bacteria": "bacterial_wilt", "potatobacteria": "bacterial_wilt", "potatobacterialwilt": "bacterial_wilt",
}


def label_of(dataset, folder):
    name = re.sub("[^a-z]", "", folder.lower())
    if dataset != "potato-disease" and "potato" not in name:
        return None
    return ALIASES.get(name)


def find_pictures(root, datasets=FOLDERS):
    """label -> files. The same picture twice is used once, so it cannot be in training and test."""
    found, seen, skipped = defaultdict(list), {}, Counter()
    for dataset in datasets:
        for f in sorted((root / dataset).rglob("*")):
            if f.suffix.lower() not in PICTURES:
                continue
            label = label_of(dataset, f.parent.name)
            if label is None:
                skipped[f"{dataset}/{f.parent.name}"] += 1
                continue
            key = hashlib.sha1(f.read_bytes()).hexdigest()
            if key in seen:
                if seen[key] != label:
                    print("Same picture with two labels, first one kept:", f)
                continue
            seen[key] = label
            found[label].append(f)
    for name, n in skipped.items():
        print(f"Not used: {name} ({n} pictures)")
    return {k: v for k, v in sorted(found.items()) if len(v) >= MIN_IMAGES}


def split(found):
    """70 % training, 15 % validation, 15 % test, for every label."""
    parts = ([], [], [])
    for i, files in enumerate(found.values()):
        files = files[:]
        random.Random(SEED).shuffle(files)
        a, b = int(len(files) * .7), int(len(files) * .85)
        for part, some in zip(parts, (files[:a], files[a:b], files[b:])):
            part += [(str(f), i) for f in some]
    return parts


def dataset(tf, items, training=False):
    paths, labels = zip(*items)

    def load(path, label):
        p = tf.image.decode_image(tf.io.read_file(path), channels=3, expand_animations=False)
        s = tf.minimum(tf.shape(p)[0], tf.shape(p)[1])
        p = tf.image.resize_with_crop_or_pad(p, s, s)  # the middle square, the same as in the app
        p = tf.image.resize(p, (SIZE, SIZE), method="area")
        p.set_shape((SIZE, SIZE, 3))
        return p, label

    def field_photo(p, label):
        """Phone photos in a field: light, colour, blur and noise change."""
        p = tf.image.random_flip_up_down(tf.image.random_flip_left_right(p))
        p = tf.image.rot90(p, tf.random.uniform([], 0, 4, tf.int32))
        p = tf.image.random_brightness(p, 40)
        p = tf.image.random_contrast(p, .7, 1.3)
        p = tf.image.random_saturation(tf.clip_by_value(p, 0, 255) / 255, .7, 1.3) * 255
        if tf.random.uniform([]) < .3:
            small = tf.random.uniform([], 80, 180, tf.int32)
            p = tf.image.resize(tf.image.resize(p, (small, small), method="area"), (SIZE, SIZE))
        if tf.random.uniform([]) < .5:
            p += tf.random.normal((SIZE, SIZE, 3), stddev=tf.random.uniform([], 0, 25))
        return tf.clip_by_value(p, 0, 255), label

    d = tf.data.Dataset.from_tensor_slices((list(paths), list(labels)))
    if training:
        d = d.shuffle(len(items), seed=SEED)
    d = d.map(load, tf.data.AUTOTUNE)
    if training:
        d = d.map(field_photo, tf.data.AUTOTUNE)
    return d.batch(BATCH).prefetch(tf.data.AUTOTUNE)


def train(tf, parts, names):
    keras = tf.keras
    base = keras.applications.MobileNetV3Large((SIZE, SIZE, 3), include_top=False, weights=None if SAMPLE else "imagenet", pooling="avg", include_preprocessing=True)
    base.trainable = False
    x = keras.Input((SIZE, SIZE, 3))  # plain 0-255 values
    y = keras.layers.Dense(len(names), activation="softmax")(keras.layers.Dropout(.3)(base(x, training=False)))
    model = keras.Model(x, y)
    count = Counter(i for _, i in parts[0])
    weight = {i: len(parts[0]) / (len(names) * n) for i, n in count.items()}
    fit, check = dataset(tf, parts[0], True), dataset(tf, parts[1])
    for rate, epochs in zip((1e-3, 1e-5), EPOCHS):
        model.compile(keras.optimizers.Adam(rate), "sparse_categorical_crossentropy", ["accuracy"])
        model.fit(fit, validation_data=check, epochs=epochs, class_weight=weight, callbacks=[keras.callbacks.EarlyStopping(patience=3, restore_best_weights=True)])
        base.trainable = True  # the frozen batch statistics stay, because of training=False
    return model


def export(tf, model, parts):
    """Whole numbers only (int8 inside). Bytes in, bytes out: that is what the app expects."""
    def some():
        for p, _ in dataset(tf, random.Random(SEED).sample(parts[0], min(200, len(parts[0])))).unbatch().batch(1):
            yield [tf.cast(p, tf.float32)]
    c = tf.lite.TFLiteConverter.from_keras_model(model)
    c.optimizations = [tf.lite.Optimize.DEFAULT]
    c.representative_dataset = some
    c.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS_INT8]
    c.inference_input_type = c.inference_output_type = tf.uint8
    return c.convert()


def test(tf, file, items, names):
    """Tests the exported file itself, not the big model before export."""
    import numpy as np
    net = tf.lite.Interpreter(model_content=file)
    net.allocate_tensors()
    into, out = net.get_input_details()[0], net.get_output_details()[0]
    scale, zero = out["quantization"]
    real, guess, sure = [], [], []
    for p, label in dataset(tf, items).unbatch().batch(1):
        net.set_tensor(into["index"], np.clip(np.round(p.numpy()), 0, 255).astype(np.uint8))
        net.invoke()
        scores = (net.get_tensor(out["index"])[0].astype(float) - zero) * scale
        real.append(int(label[0]))
        guess.append(int(scores.argmax()))
        sure.append(scores.max())
    real, guess, sure = map(np.array, (real, guess, sure))
    n = len(names)
    matrix = np.zeros((n, n), int)
    np.add.at(matrix, (real, guess), 1)
    f1 = [2 * matrix[i, i] / max(1, matrix[i].sum() + matrix[:, i].sum()) for i in range(n)]
    shown = sure >= .6
    return {"accuracy": float((real == guess).mean()), "f1": float(np.mean(f1)), "matrix": matrix,
            "shown": float(shown.mean()), "shown_right": float((real == guess)[shown].mean()) if shown.any() else 0.0}


def make_sample():
    """Made-up colour pictures. SAMPLE - not real data."""
    import tempfile

    import numpy as np
    import tensorflow as tf
    root = Path(tempfile.mkdtemp())
    rng = np.random.default_rng(SEED)
    for name, colour in (("Healthy", (60, 160, 50)), ("Early Blight", (150, 120, 40)), ("Late Blight", (80, 60, 40))):
        folder = root / "potato-disease" / name
        folder.mkdir(parents=True)
        for i in range(30):
            p = np.clip(rng.normal(colour, 25, (240, 260, 3)), 0, 255).astype(np.uint8)
            (folder / f"{i}.jpg").write_bytes(tf.io.encode_jpeg(p).numpy())
    return root


def main():
    import tensorflow as tf
    tf.keras.utils.set_random_seed(SEED)
    found = find_pictures(make_sample() if SAMPLE else DATA_DIR)
    names = list(found)
    print({k: len(v) for k, v in found.items()})
    if not {"healthy", "potato_early_blight", "potato_late_blight"} <= set(names):
        sys.exit("Healthy, early blight and late blight are needed. Check the folder names in ALIASES.")
    parts = split(found)
    file = export(tf, train(tf, parts, names), parts)
    result = test(tf, file, parts[2], names)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / "leaf_doctor.tflite").write_bytes(file)
    (OUT_DIR / "labels.txt").write_text("\n".join(names) + "\n", encoding="utf8")
    print(f"Saved {len(file) / 1e6:.1f} MB to {OUT_DIR}")
    report(Path(__file__).with_name("REPORT.md"), "Leaf Doctor", "Potato Disease Classification, DOI 10.21227/n3ce-a694, and the potato classes of LeafNet, DOI 10.21227/epxf-hr31",
           {"The exported phone model": {**result, "name": "MobileNetV3 Large, int8", "cv": {}, "train_rows": len(parts[0]), "test_rows": len(parts[2]), "classes": names}}, [
               f"The app shows a result at 60% or more. In the test that was {result['shown']:.0%} of the pictures, and {result['shown_right']:.0%} of those were right.",
               "Pictures of the same plant can be in training and in the test. Real field photos can give lower numbers. Test with photos from Nuwara Eliya.",
               "The model always chooses one of its classes, also for a photo that is not a potato leaf.",
               "The noise is added by the script. The clean and noisy pictures of the Mobile Camera Denoising dataset have no disease names, so they are not used for training.",
           ])


if __name__ == "__main__":
    main()
