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
| `STORE` | `memory` (default with `DUMMY_AUTH`) or `firestore` (always with real sign-in) |
| `STORAGE_BUCKET` | Cloud Storage bucket for leaf photos and certificates. Without it, sending a photo answers 501 |
| `RTDB_URL` | Address of the Realtime Database. The backend writes there who owns a device |
| `MODEL_SOURCE` | `rules` (now) or `trained` (needs the files in `MODEL_DIR` and `requirements-ml.txt`) |
| `SEED` | `true` = start with the sample people in `seed/demo.json` (default, only with `DUMMY_AUTH`) |
| `PAYHERE_MERCHANT_ID`, `PAYHERE_MERCHANT_SECRET` | From the PayHere account. Always both. Keep the secret in `.env` or the cloud settings, never in Git |
| `PAYHERE_LIVE` | `false` = sandbox (default), `true` = real money |
| `PAYHERE_EMAIL` | PayHere needs an email address for each payment. Farmers have none, so this one is used |
| `PUBLIC_URL` | The `https://` address of this service. PayHere sends the result there, so it cannot be `localhost` |
| `PUSH` | `true` = send push messages with Firebase Cloud Messaging |
| `ALLOWED_ORIGINS` | Web addresses that may call the API |

## Where records are kept

`app/db.py` has two stores with the same calls. `Memory` is for development and forgets everything when the backend stops. `Cloud` is Firestore. Changes that belong together (a booking and its free time, a payment and the plan) are saved as one step, so two people cannot get the same time and a payment message that comes twice counts once.

| Collection | Holds |
|---|---|
| `users` | Farmers, with their field, device and plan |
| `officers`, `admins` | Soil officers and admin names |
| `bookings`, `soilReports` | Visits and their reports |
| `payments`, `system/receipts` | Payments and the last receipt number |
| `notifications/{uid}/items`, `pushTokens` | Messages and the phones for push |
| `scans`, `cropRules`, `alerts`, `auditLog` | Expert review, changed crop rules, broadcasts and admin actions |

This differs from section 9 of the brief: a farmer has one field for now, so there are no `fields` and `devices` collections. Crop advice and rotation plans are kept on the phone, not in Firestore.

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

`/v1/scans` takes leaf photos from farmers, `/v1/admin/scans` is for admins. Photos must be JPEG, up to 2 MB. The record is in `scans` and the photo in `leaves/{uid}/{id}.jpg`.

## Payments

1. The app calls `POST /v1/payments` with a plan. The price comes from the backend, never from the app.
2. The app opens `/pay/{token}`, which sends the farmer to PayHere. The app never sees a card number. The page works for 30 minutes.
3. PayHere calls `/v1/payments/payhere/notify`. Merchant, signature, amount and currency must all be right before a plan changes. A message that comes twice counts once. If the bank takes the money back, the plan ends.

With `DUMMY_AUTH` and no PayHere keys, a test page replaces PayHere. It sends the same signed message.

Without PayHere keys and with real sign-in, starting a payment answers 501.

## Soil officers and visits

- An officer applies with `POST /v1/officer/apply` and works after an admin approves. Only admins can open the certificate photo.
- A farmer books 2 to 30 days ahead at 9:00 AM, 11:00 AM or 2:00 PM. One officer cannot be booked twice for the same time.
- The officer sees the farmer's phone number only after accepting.
- Only an accepted visit can get a soil report. `/v1/recommend/crop` can then use its `soilReportId`.
- The booking fee is shown but **not collected**. The design has no payment step for a visit.

## Admin

All `/v1/admin` calls need the `admin` role. Each change is written to the audit log with the admin, time and IP address. A changed crop rule is used for the next crop advice. A paused farmer gets 403 on every call.

## Not here yet

- Sending a broadcast at a later time. It needs a scheduler.
- `MODEL_SOURCE=trained` in Docker: build with `--build-arg ML=1` and give the model folder with `MODEL_DIR`.
