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
| `X-Dev-User`, `X-Dev-Role` | Not settings but request headers. With `DUMMY_AUTH` they choose who is calling. Ignored with real sign-in |
| `FIREBASE_PROJECT_ID` | Needed when `DUMMY_AUTH` is not `true` |
| `MODEL_SOURCE` | `rules` (now) or `trained` (needs the files in `MODEL_DIR` and `requirements-ml.txt`) |
| `PAYHERE_MERCHANT_ID`, `PAYHERE_MERCHANT_SECRET` | From the PayHere account. Always both. Keep the secret in `.env` or the cloud settings, never in Git |
| `PAYHERE_LIVE` | `false` = sandbox (default), `true` = real money |
| `PAYHERE_EMAIL` | PayHere needs an email address for each payment. Farmers have none, so this one is used |
| `PUBLIC_URL` | The `https://` address of this service. PayHere sends the result there, so it cannot be `localhost` |
| `PUSH` | `true` = send push messages with Firebase Cloud Messaging |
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

## Expert review

`/v1/scans` takes leaf photos from farmers, `/v1/admin/scans` is for admins. Photos must be JPEG, up to 2 MB. The store in `app/scans.py` keeps the last 200 in memory, only with `DUMMY_AUTH`. Without it the calls answer "not connected yet" (501) until the Firestore store is added.

## Payments

1. The app calls `POST /v1/payments` with a plan. The price comes from the backend, never from the app.
2. The app opens `/pay/{token}`, which sends the farmer to PayHere. The app never sees a card number. The page works for 30 minutes.
3. PayHere calls `/v1/payments/payhere/notify`. Merchant, signature, amount and currency must all be right before a plan changes. A message that comes twice counts once. If the bank takes the money back, the plan ends.

With `DUMMY_AUTH` and no PayHere keys, a test page replaces PayHere. It sends the same signed message.

Plans, payments and notifications are kept in memory and are forgotten when the backend stops. Without `DUMMY_AUTH` these calls answer 501 until the Firestore store is added.

## Not here yet

- Broadcast messages (Phase 6).
- Reading saved soil reports and admin crop rules from Firestore. Send `soilReport` in the request for now.
- `MODEL_SOURCE=trained` in Docker: build with `--build-arg ML=1` and give the model folder with `MODEL_DIR`.
