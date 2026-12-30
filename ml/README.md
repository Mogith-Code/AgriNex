# Training

Nothing is trained yet. The app uses the rule-based version until then.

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

## Leaf Doctor

1. Put `leafnet.zip` and `potato-disease.zip` in Google Drive under `AgriNex/datasets/` (keep them zipped).
2. Open `ml/leaf/AgriNex_Leaf_Doctor.ipynb` in Colab and run the cells from top to bottom.
3. The result is in Drive under `AgriNex/leaf-doctor/result/`. Copy `leaf_doctor.tflite` and `labels.txt` to `app/assets/models/` and `REPORT.md` to `ml/leaf/`.

`ml/leaf/classes.py` lists 86 classes of 15 plants. Classes with fewer than 100 different photos are left out (3 of tea, 1 of coffee), so the model has 82. After a change in the scripts run `python ml/leaf/make_notebook.py`.
Labels look like `tomato__late_blight`. The app does not know this format yet: it needs the plant choice first.

## Test the code without data

`ml/samples/` has a few made-up rows with the right column names. `--sample` uses them. It refuses to write to `ml/models/` and writes no report.

```powershell
$env:AGRINEX_OUT = "$env:TEMP\agrinex-sample"; python ml/crop/train_crop.py --sample
```

## To check with the real files

- The column names of the AquaIntel files (top of `train_watering.py`).
- The crop dataset has no soil moisture column. The brief asks for moisture in the sensors-only model, so that model works without it.
- Units of N, P, K and rainfall.
- How model scores and rule scores are joined in one list (`TrainedCrops` in `backend/app/models.py`).
