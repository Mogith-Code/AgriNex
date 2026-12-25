# AgriNex backend

FastAPI service for crop, fertilizer, watering and rain advice.

## Start it on this computer

```powershell
python -m venv backend/.venv
```
```powershell
backend/.venv/Scripts/python -m pip install -r backend/requirements-dev.txt
```
```powershell
python tool/run_api.py
```

Open `http://localhost:8000/docs` to try every call. `docs/agrinex.postman_collection.json` can be imported in Postman.

## Settings

See `.env.example`. They are environment variables.

| Name | Meaning |
|---|---|
| `DUMMY_AUTH` | `true` = no sign-in check, for development. Refused on Cloud Run |
| `FIREBASE_PROJECT_ID` | Needed when `DUMMY_AUTH` is not `true` |
| `MODEL_SOURCE` | `rules` (now) or `trained` (needs the files in `MODEL_DIR` and `requirements-ml.txt`) |
| `ALLOWED_ORIGINS` | Web addresses that may call the API |

## Crop rules

`app/crop_rules.json` has 8 crops. Fertilizer amounts, and pH, temperature and days where the page gives them, come from the Department of Agriculture page in `source`. Values listed in `toCheck` are our own first estimates. **An agriculture officer must check these before farmers use them.**

How it ranks:

1. Each reading gets 100 in the middle of the crop's range, 90 at the edge, and less outside.
2. The score joins pH (weight 3), air temperature (3), moisture (2) and low nitrogen (2). A missing reading is left out, never guessed.
3. Crops of the same family as the last crops (2 seasons) are removed.
4. P, K and EC are accepted but do not change the rule score. The trained model will use N, P and K.

## Tests

```powershell
cd backend; .venv/Scripts/python -m pytest -q
```

## Not here yet

- Payments and broadcast (Phase 5 and 6).
- Reading saved soil reports and admin crop rules from Firestore. Send `soilReport` in the request for now.
- `MODEL_SOURCE=trained` in Docker: build with `--build-arg ML=1` and give the model folder with `MODEL_DIR`.
