# AgriNex

Smart crop advice, watering and leaf checks for farmers in Sri Lanka. The full build brief is in [CLAUDE.md](CLAUDE.md).

| Folder | What it is |
|---|---|
| `app` | Phone app for farmers and soil officers (Flutter, Android and iPhone) |
| `admin` | Admin panel (Flutter Web) |
| `packages/agrinex_ui` | Colours, text styles, icons, logo and the dummy/real switches, shared by both apps |
| `firebase` | Security rules and indexes |
| `tool` | Device simulator, test runner for the browser and the Figma design check |
| `docs` | [Test log](docs/TEST-LOG.md) |
| `firmware` | ESP32 field device, see [firmware/README.md](firmware/README.md) |
| `backend` | FastAPI service, see [backend/README.md](backend/README.md) |
| `ml` | Training code, waits for the datasets, see [ml/README.md](ml/README.md) |

## Run it

```powershell
cd app
flutter pub get
flutter run
```

Same for `admin`, with `flutter run -d chrome`.
In a browser you can open any screen by its Figma ID, for example `/#/F19` or `/#/A03`.

Demo sign-in: any number like `77 123 4567` and the code `123456`. For the soil officer use `71 234 5678`.
Demo payment: Card works, Mobile wallet fails, so both result screens can be shown.

## Dummy or real

`true` = dummy data, `false` = the real service. Everything is `true` by default.

| Switch | Controls |
|---|---|
| `USE_DUMMY` | All of the ones below at once |
| `DUMMY_AUTH` | Sign-in (Firebase phone code) |
| `DUMMY_PAYMENTS` | PayHere |
| `DUMMY_DATA` | Database records |
| `DUMMY_DEVICE` | Field device readings and pump |
| `DUMMY_MODELS` | Crop advice and Leaf Doctor |

```powershell
flutter run --dart-define=DUMMY_AUTH=false
```

The field device and crop advice are connected so far. Any other switch set to `false` shows a "not connected" message, never made-up data.

## Live device without hardware

The simulator plays the device and its database on this computer. It runs the real watering rules.

```powershell
node tool/device_sim/server.mjs
```

Open `http://localhost:8200` to change the soil moisture, unplug the probe or cut the internet. Add `--speed 60` to make one second count as one minute. Then start the app with:

```powershell
flutter run -d chrome --dart-define=DUMMY_DEVICE=false --dart-define=RTDB_URL=http://localhost:8200 --dart-define=DEVICE_SETUP_URL=http://localhost:8200
```

With Firebase later, only `RTDB_URL` changes to the project's address, and the sign-in token is added.

## Real crop advice

Start the backend with `python tool/run_api.py`, then start the app with:

```powershell
flutter run -d chrome --dart-define=DUMMY_CROPS=false
```

On an Android emulator add `--dart-define=API_BASE_URL=http://10.0.2.2:8000`.

## Tests

```powershell
flutter test
```

If Windows blocks `flutter_tester.exe`, run the same tests in Chrome:

```powershell
flutter build web --debug --no-web-resources-cdn -t test/all_tests.dart -o build/webtest
python ../tool/web_run.py build/webtest
```

`tool/design_check/compare.py` compares the text, size and weight on every screen with the Figma frames.

## Secrets

Never commit `.env`, service account keys or the PayHere secret. `.gitignore` already blocks the usual file names.
