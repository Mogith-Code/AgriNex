<div align="center">

<img src="Assets/brand/FullLogo.png" alt="AgriNex logo" width="200">

# AgriNex

**Right crop, right water, healthy leaves.**

[Watch the explanation video](docs/media/agrinex-explanation.mp4) · [Figma design](https://www.figma.com/design/twKB6jt28PnMGWSi1js8Bq/AgriNex) · [Run it](#run-it) · [Field device](firmware/README.md)

</div>

<img src="docs/media/field-device.jpg" alt="The AgriNex field device prototype with its power supply" width="100%">

AgriNex helps farmers in Sri Lanka choose a crop, water it on time and spot sick
leaves. It joins a phone app, a low-cost ESP32 field device and an admin panel.

The full build brief is in [CLAUDE.md](CLAUDE.md).

| Folder | What it is |
|---|---|
| `app` | Phone app for farmers and soil officers (Flutter, Android and iPhone) |
| `admin` | Admin panel (Flutter Web) |
| `packages/agrinex_ui` | Colours, text styles, icons, logo and the dummy/real switches, shared by both apps |
| `firebase` | Security rules and their tests, see [firebase/README.md](firebase/README.md) |
| `tool` | Device simulator, sample people for Firebase, icons, test runner for the browser and the Figma design check |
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

Demo sign-in. Nothing is checked, any password with 8 or more characters works:

| Email | Opens |
|---|---|
| `mogith@agrinex.lk`, or "Continue with Google" | The sample farmer of the design |
| `renujaan@agrinex.lk`, or Google on "I am a soil officer" | The soil officer |
| Any other email | A new, empty account on the Free plan |

A shorter password shows "Wrong email or password". The admin panel needs no password in the demo.

The app remembers who is signed in, the profile, the plan and the payments on the phone.
Demo payment: Card works, Mobile wallet fails, so both result screens can be shown.

## Android demo app

```powershell
cd app; flutter build apk --debug --target-platform android-arm64,android-arm
```

The file is `app/build/app/outputs/flutter-apk/app-debug.apk`. Copy it to a phone and open it. The phone asks once to allow apps from this source. The demo works without internet.

This is a test build: bigger and a little slower than a store app. The normal `flutter build apk --release` stops on the current build PC, because Windows (Application Control) blocks Flutter's `gen_snapshot.exe`. It should work on a PC without that block. A store app also needs your own signing key.

## Dummy or real

`true` = dummy data, `false` = the real service. Everything is `true` by default.

| Switch | Controls |
|---|---|
| `USE_DUMMY` | All of the ones below at once |
| `DUMMY_AUTH` | Sign-in with Google or email (Firebase) |
| `DUMMY_PAYMENTS` | PayHere |
| `DUMMY_NOTICES` | Notifications from the backend. Push messages also need `DUMMY_AUTH=false` |
| `DUMMY_DATA` | Database records |
| `DUMMY_DEVICE` | Field device readings and pump |
| `DUMMY_MODELS` | Crop advice and Leaf Doctor (or only one: `DUMMY_CROPS`, `DUMMY_LEAF`) |
| `DUMMY_CAMERA` | Phone camera, gallery and QR scanner. `true` = sample leaf photos |
| `DUMMY_BOOKINGS` | Soil officers, bookings, visits and soil reports in the app |
| `DUMMY_ADMIN` | Admin panel: farmers, devices, officers, payments, crop rules, broadcasts and audit log |
| `DUMMY_EXPERT` | "Ask an expert" in the app and Leaf Doctor Review in the admin panel |

```powershell
flutter run --dart-define=DUMMY_AUTH=false
```

The field device, crop advice, camera, expert review, payments, notifications, soil officers and the admin panel are connected so far. The Firebase sign-in is written but needs your project (see below). `DUMMY_LEAF=false` needs the trained model files. Any other switch set to `false` shows a "not connected" message, never made-up data.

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

## Real camera and expert review

Start the backend with `python tool/run_api.py`. Then start the app and the admin panel:

```powershell
cd app; flutter run --dart-define=DUMMY_CAMERA=false --dart-define=DUMMY_EXPERT=false
```
```powershell
cd admin; flutter run -d chrome --dart-define=DUMMY_EXPERT=false
```

Without a trained model the app never names a disease on a real photo. It offers an expert. The sample photos still show the fixed demo results. With `DUMMY_AUTH` the backend keeps photos in memory and forgets them when it stops.

## Payments and notifications

Start the backend with `python tool/run_api.py`, then start the app with:

```powershell
cd app; flutter run -d chrome --dart-define=DUMMY_PAYMENTS=false --dart-define=DUMMY_NOTICES=false
```

Without PayHere keys the backend shows its own test page with Approve, Decline and Cancel. No money is taken. To use the PayHere sandbox, see [backend/README.md](backend/README.md).

## Soil officers and admin panel

Start the backend with `python tool/run_api.py` and the simulated device with `node tool/device_sim/server.mjs`. Then:

```powershell
cd app; flutter run -d chrome --dart-define=DUMMY_BOOKINGS=false --dart-define=DUMMY_NOTICES=false
```
```powershell
cd admin; flutter run -d chrome --dart-define=DUMMY_ADMIN=false --dart-define=DUMMY_EXPERT=false --dart-define=DUMMY_DEVICE=false --dart-define=RTDB_URL=http://localhost:8200
```

1. As a farmer: Crops → Get a soil test → Soil officer → Book.
2. As the soil officer: I am a soil officer → Continue with Google. Accept the request and send the report.
3. In the admin panel: approve officers, pause a farmer, change a crop rule or send an alert.

The backend starts with a few sample people from `seed/demo.json`. The admin panel marks them "Sample". Set `SEED=false` in the backend to start empty.

## Add Firebase

People sign in with Google or with email and a password. Both are free, no SMS is sent. Admins use email only.

1. Make the Firebase project. Under Authentication switch on **Google** and **Email/Password**.
2. Add an Android app with the ID `lk.agrinex.app` and the SHA-1 of the PC that builds the app. Save its `google-services.json` in `app/android/app/`.
3. Add a web app for the admin panel. Save its `firebaseConfig` block in a text file.
4. Turn both files into settings:

```powershell
python tool/firebase_defines.py --web web-config.txt
```

5. Start the app, and the admin panel:

```powershell
cd app; flutter run --dart-define=DUMMY_AUTH=false --dart-define-from-file=firebase.defines.json
```
```powershell
cd admin; flutter run -d chrome --dart-define=DUMMY_AUTH=false --dart-define-from-file=firebase.defines.json
```

6. Follow [firebase/README.md](firebase/README.md) to put the security rules, the first admin and the sample people in the project.
7. Start the backend with `FIREBASE_PROJECT_ID` and without `DUMMY_AUTH`. It then keeps everything in Firestore. `STORAGE_BUCKET` is needed for photos.

An iPhone also needs the iOS client ID in `app/ios/Runner/Info.plist` (`GIDClientID` and its URL scheme).

`PHONE_SIGN_IN=true` brings back the sign-in with an SMS code. Real SMS need a paid Firebase plan.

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
