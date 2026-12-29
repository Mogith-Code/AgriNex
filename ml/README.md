# Training

The datasets are not here yet, so nothing is trained. The app uses the rule-based version until then.

## When the datasets arrive

1. Put each one in `ml/data/<folder>/` (git-ignored), or in Google Drive under `AgriNex/datasets/<folder>/`.
2. In Colab, connect Drive and set `AGRINEX_DATA=/content/drive/MyDrive/AgriNex/datasets`.
3. Install `backend/requirements-ml.txt`, then run:

```powershell
python ml/crop/train_crop.py
```
```powershell
python ml/crop/train_fertilizer.py
```
```powershell
python ml/watering/train_watering.py
```

Each script checks the column names, compares the models, saves to `ml/models/` and writes a report with the measured numbers. Then start the backend with `MODEL_SOURCE=trained`.

For Leaf Doctor use Colab with a GPU, and install `tensorflow`:

```powershell
python ml/leaf/train_leaf.py
```

Copy `leaf_doctor.tflite` and `labels.txt` from `ml/models/` to `app/assets/models/` and start the app with `--dart-define=DUMMY_LEAF=false`.

## Test the code without data

`ml/samples/` has a few made-up rows with the right column names. `--sample` uses them. It refuses to write to `ml/models/` and writes no report.

```powershell
$env:AGRINEX_OUT = "$env:TEMP\agrinex-sample"; python ml/crop/train_crop.py --sample
```

## To check with the real files

- The column names of the AquaIntel files (top of `train_watering.py`).
- The crop dataset has no soil moisture column. The brief asks for moisture in the sensors-only model, so that model works without it.
- The class folder names of the leaf datasets (`ALIASES` in `train_leaf.py`).
- Units of N, P, K and rainfall.
- How model scores and rule scores are joined in one list (`TrainedCrops` in `backend/app/models.py`).
