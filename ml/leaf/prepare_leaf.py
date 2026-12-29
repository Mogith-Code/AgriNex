"""Step 1 of Leaf Doctor (no GPU needed): picks the photos, makes them small, saves them as one zip.

Reads leafnet.zip and potato-disease.zip (or the unpacked folders). Writes leaf_photos.zip.
"""
import hashlib
import io
import os
import random
import shutil
import sys
import zipfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1]))
from classes import FOLDERS  # noqa: E402
from common import DATA_DIR, SEED  # noqa: E402

CAP = 1000  # photos for one disease, so that one plant does not dominate
SIDE = 256
PICTURES = {".jpg", ".jpeg", ".png"}


def small(data):
    """The middle square, the same as in the app."""
    from PIL import Image, ImageOps
    p = Image.open(io.BytesIO(data))
    p = ImageOps.fit(p.convert("RGB"), (SIDE, SIDE), Image.Resampling.BOX)
    out = io.BytesIO()
    p.save(out, "JPEG", quality=92)
    return out.getvalue()


def sources(root):
    """label -> [(name, function that reads the photo)]"""
    found = defaultdict(list)
    for dataset, folders in FOLDERS.items():
        packed = next(iter(sorted(root.rglob(f"{dataset}.zip"))), None)
        if packed:
            z = zipfile.ZipFile(packed)
            items = [(i.filename, lambda z=z, i=i: z.read(i)) for i in z.infolist() if not i.is_dir()]
        else:
            items = [(f.relative_to(root).as_posix(), f.read_bytes) for f in sorted((root / dataset).rglob("*")) if f.is_file()]
        if not items:
            sys.exit(f"{dataset}.zip not found in {root}. Upload it first.")
        seen = set()
        for name, read in items:
            path = Path(name)
            label = folders.get(path.parent.name)
            if label and path.suffix.lower() in PICTURES:
                seen.add(path.parent.name)
                found[label].append((name, read))
        if missing := set(folders) - seen:
            sys.exit(f"{dataset}: these folders were not found: {sorted(missing)}. Is the upload complete?")
    return dict(sorted(found.items()))


def prepare(root, out, cap=CAP):
    """The same picture twice is used once, so it cannot be in training and in the test."""
    seen, counts, broken = set(), {}, 0
    part = Path(f"{out}.part")
    with zipfile.ZipFile(part, "w", zipfile.ZIP_STORED) as z, ThreadPoolExecutor(os.cpu_count()) as pool:
        for label, items in sources(root).items():
            random.Random(SEED).shuffle(items)
            items, n = iter(items), 0
            while n < cap:
                batch = []
                for _, read in items:
                    data = read()
                    key = hashlib.sha1(data).digest()
                    if key not in seen:
                        seen.add(key)
                        batch.append(pool.submit(small, data))
                    if len(batch) >= min(64, cap - n):
                        break
                if not batch:
                    break
                for job in batch:
                    try:
                        z.writestr(f"{label}/{n:04d}.jpg", job.result())
                        n += 1
                    except OSError:
                        broken += 1
            counts[label] = n
            print(f"{label}: {n}", flush=True)
    part.replace(out)
    print(f"{sum(counts.values())} photos, {len(counts)} classes, {broken} broken files left out")
    return counts


def main():
    out = Path(os.environ.get("AGRINEX_WORK", ".")) / "leaf_photos.zip"
    if out.exists():
        print(f"{out} is ready. Delete it to make it again.")
        return
    out.parent.mkdir(parents=True, exist_ok=True)
    root = DATA_DIR
    if copy := os.environ.get("AGRINEX_LOCAL"):  # reading thousands of photos from Drive is slow
        root = Path(copy)
        root.mkdir(parents=True, exist_ok=True)
        for dataset in FOLDERS:
            packed = next(iter(sorted(DATA_DIR.rglob(f"{dataset}.zip"))), None)
            if not packed:
                sys.exit(f"{dataset}.zip not found in {DATA_DIR}. Upload it first.")
            here = root / packed.name
            if not here.exists() or here.stat().st_size != packed.stat().st_size:
                print(f"Copying {packed.name} from Drive", flush=True)
                shutil.copyfile(packed, here)
    prepare(root, out)


if __name__ == "__main__":
    main()
