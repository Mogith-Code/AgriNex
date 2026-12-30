# Test log

## Phase 7b – Google and email sign-in, new entry screens (28 December 2026)

| Check | Result |
|---|---|
| `flutter analyze` on app and admin | No issues |
| App tests | 388 passed (21 new) |
| Admin tests | 70 passed (2 new) |
| Backend tests, records in memory | 146 passed (4 new) |
| Backend tests on the Firebase emulators (Firestore and sign-in) | 86 passed, 1 skipped |
| Security rules in the Firebase emulators | 32 passed |
| Firmware rules and device simulator | 23 passed |
| Text of the 13 changed or new screens compared with Figma | 121 of 122 texts match. The last one is the hidden password |
| Text of all 102 frames compared with Figma | 2,614 of 2,698 texts match |
| Android app (test build) | Builds, and runs on a Pixel 9 emulator with Android 15 |

Tried by hand on the Android emulator: the three entry pages, a wrong password, Google sign-in, closing and opening again, sign-out, a new email account with its profile, the soil officer's sign-in and "Forgot password". The emulator is slow: the test build needs about 10 seconds to start there.

### New in this phase

- Sign-in with Google or with email and a password, "Forgot password" and stay signed in. SMS codes are off (`PHONE_SIGN_IN=false`), because real SMS are not free.
- F02–F04 have drawn plants that move. Tap to grow the plant, water it or scan the leaf. Swipe, Next, Skip and Back work.
- New screens F08A, F08B, F08C and O01A. The mobile number is now typed on F09.
- Admin A01 and A02: one card on a full picture. The sign-in is connected to Firebase and lets only admins in.
- A farmer who signs in on a new phone gets the saved profile back.
- A soil officer who waits for approval sees O03 again at the next start.
- `tool/firebase_defines.py` turns the files of the Firebase console into settings.

### What is real and what is sample

| Real | Sample or simulated |
|---|---|
| Screens, checks, and the code for Firebase sign-in | In the demo no password is checked, and the Google button opens a sample person |
| Backend, database code and security rules, tested in emulators | All people, readings, payments and alerts in the demo |

A typed mobile number is not proven. The app shows it to the soil officer, but it never decides who somebody is.

### Not tested yet

- The real Google and email sign-in in both apps, and the reset email. They need the team's Firebase project.
- Everything under "Not tested yet" of Phase 7: PayHere sandbox, push messages, a real phone, a release build, an iPhone and real ESP32 hardware.

### Differences from Figma, on purpose

- The Google logo in Figma is a placeholder. The app uses Google's own logo, as Google asks.
- O02: "Forgot password?" added. Officers can forget it too.
- A01: "Demo mode: no password needed" shows only in the demo.

## Phase 7 – Ready for the demo (26 December 2026)

| Check | Result |
|---|---|
| `flutter analyze` on app and admin | No issues |
| App tests | 367 passed (5 new) |
| Admin tests | 68 passed |
| Backend tests, records in memory | 142 passed |
| Backend tests on the Firebase emulators (Firestore and sign-in) | 84 passed, 1 skipped |
| Security rules in the Firebase emulators | 32 passed |
| Firmware rules and device simulator | 23 passed |
| Text compared with Figma | 2,579 of 2,670 texts match, same as before |
| Android app (test build) | Builds, and runs on a Pixel 9 emulator with Android 15 |

Tried by hand on the Android emulator: sign-in, home, live monitoring, water now, crop advice, leaf scan with result, sign-out, soil officer home, closing and opening again, and starting in flight mode.

Problems found on Android and fixed:

- The keyboard hid the main button. It now stays above the keyboard.
- The greeting was cut on phones narrower than the design. Long titles now get smaller.
- Back on a tab closed the app. It now goes to Home first.
- The app still had Flutter's own icon. It now has the AgriNex logo.

### New in this phase

- All backend records can be kept in Firestore, photos in Cloud Storage. Memory is only used for development.
- Stricter security rules: only the backend writes.
- A script for the sample people and the first admin.
- "No internet" (F67) shows on the home screen when nothing could be read, with a working "Try again". A soil officer who starts without internet can try again too.
- The field name, greeting and time are the farmer's own in live mode.

### What is real and what is sample

| Real | Sample or simulated |
|---|---|
| All screens, navigation and checks | The demo app: every person, reading, payment and alert |
| Backend, database code and security rules, tested in emulators | Crop advice from rules, leaf results for 3 sample photos (both tagged "Demo result") |
| Watering rules on the device | Device readings, from the simulator |

### Not tested yet

- A real Firebase project, real SMS, real push messages and the PayHere sandbox. They need the team's accounts.
- Cloud Storage and the device owner in the Realtime Database were tested with stand-ins only.
- A real Android phone. Only the emulator was used.
- A release build. Windows blocks Flutter's `gen_snapshot.exe` on this PC.
- An iPhone. That needs a Mac.
- Real ESP32 hardware, and the latest sketch in Wokwi.

### Still open

- Broadcasts at a later time need a scheduler.
- The booking fee is shown but not collected.

## Phase 6 – Soil officer and admin panel (26 December 2026)

| Check | Result |
|---|---|
| App tests | 362 passed (9 new, for bookings, visits, reports, officer sign-in and paused accounts) |
| Admin tests | 68 passed (21 new, with a small test server) |
| Backend tests | 121 passed. The 4 tests that Windows blocked before ran this time |
| Watering rule and simulator tests | 23 passed |
| Text compared with Figma | 2,579 of 2,670, the same as before |
| Farmer books → officer accepts → officer sends report → farmer is notified → officer earnings | Works with the backend. The farmer's report and notifications were checked on the server |
| Admin: dashboard, devices with live readings, approve an officer | Works in the browser with the backend |
| Admin: pause a farmer, change a crop rule, send an alert | The server accepts the admin panel's requests. The buttons are covered by the admin tests |
| A farmer opens admin data | Refused (403) |

Found and fixed in the browser: live admin pages showed zeros until the next click, because they did not redraw. There is a test for it now.

What is real: everything above, through the backend. What is not: the backend keeps it in memory, the sign-in code is `123456`, and the first people are samples from `seed/demo.json`.

### Not tested yet

- The admin sign-in with email and password, and admin roles. They need Firebase.
- Push messages for bookings and alerts on a real phone.
- Android and iPhone builds.

### Good to know

- All records are lost when the backend stops, until Firestore is connected (Phase 7).
- The officer's report file (photo or PDF) waits for cloud storage. The values and notes are sent.
- Alerts are sent at once. "Send tomorrow" needs a scheduler on the server.
- The disease treatment text from Crop Rules is saved but not shown in the app yet.
- The admin panel has no restart or update button for real devices, because the firmware cannot do that yet.

### To decide with the team

- The LKR 100 booking fee is shown but not collected. The design has no payment step for a visit.
- There is no payout to officers. The Earnings screen shows the visit fees of finished visits.
- Farmers cannot rate an officer yet. The design has no screen for it.

## Phase 5 – Accounts (25 December 2026)

| Check | Result |
|---|---|
| App tests | 353 passed (35 new, for accounts, plans, payments, receipts and notifications) |
| Admin tests | 47 passed |
| Backend tests | 81 passed, 4 skipped (same reason as Phase 3) |
| Watering rule and simulator tests | 23 passed |
| Text compared with Figma | 2,579 of 2,670, the same as before |
| New number → profile → plan → payment page → plan and receipt | Works in the browser with the backend |
| Declined payment, then retry and approve | Works. History shows both |
| App closed in the middle of a payment | The plan is there after opening the app again, and setup continues after the payment step |
| False PayHere messages (signature, amount, currency, merchant) | All refused, the plan does not change |

What is real: accounts and sessions on the phone, plan rules, limits, receipts (text and PDF), the payment steps and the PayHere signature check. What is not: sign-in uses the code `123456`, and payments use our own test page. No real SMS, money or push message was sent.

### Not tested yet

- Firebase sign-in and push messages. The code is written, but there is no Firebase project yet. iPhone push also needs an Apple developer account and an APNs key.
- The real PayHere sandbox. It needs a merchant account and a public `https://` address.
- The phone's share menu for receipts, and the Android and iPhone builds.

### Good to know

- With the backend, plans, payments and notifications are in memory until Firestore is connected. After a backend restart, a paid plan is gone.
- A new account's leaf scans are not kept after the app closes. They need Firestore and Cloud Storage. "Add field" also waits for the database.
- Device alerts (offline, dry soil, humidity, watering finished) are made only while the app is open. Alerts for a closed app need a job on the server.
- iPhone apps now need iOS 15 or newer, because of Firebase.

### To decide with the team

- Free plan: a farmer can type soil values for the 1 free advice, but uploading a report photo needs Soil Report. The brief lists "report upload" only for the paid plan.
- Paying early for the same plan adds time after the days that are left. Changing to another plan starts at once and the old days are lost.
- Cancelling ends the plan at once, as the design says. There is no refund.
- Each payment is for one period. The app does not take money again by itself, so "Renews on" is the day to pay again.
- Google and Apple have their own payment rules for app subscriptions. Check them before publishing in the stores.

## Phase 4 – Leaf Doctor (25 December 2026)

| Check | Result |
|---|---|
| App tests | 318 passed (12 for photos, model results, QR codes and experts, 1 for the device) |
| Admin tests | 47 passed (1 for real expert review) |
| Backend tests | 60 passed, 4 skipped (same reason as Phase 3) |
| Watering rule and simulator tests | 23 passed (2 for "less water") |
| Text compared with Figma | 2,579 of 2,670, the same as before |
| Own photo → photo check → "not sure" → expert → admin answer → app | Works in the browser with the backend |
| Camera | Works with the test camera of Chrome: live picture, take photo, check photo |
| Camera blocked | A clear message, and the gallery still works |
| "Reduce watering" on the disease screen | The simulated device lowered its limits for 2 days |

What is real: camera, gallery, photo check, sending to an expert, the admin's answer, and less watering on the device. What is not: there is no trained model. Sample photos give fixed demo results. On a real photo the app says it cannot name the disease yet.

### Not tested yet

- A real phone: camera, flash, QR scanner, and the Android and iPhone builds. The Android tools on this PC are not complete, and iPhone needs a Mac.
- Loading a real model file. Only the steps around it were tested (photo to input, scores to result, labels).
- The training script `ml/leaf/train_leaf.py`. TensorFlow is not installed here. Only reading the folders, labels and splitting were tested. Run it with `--sample` in Colab first.
- Changed firmware on Wokwi or a real ESP32. The watering rules were tested, but `sketch.ino` was not compiled again.

### Good to know

- The backend keeps expert photos in memory and forgets them when it stops. Firestore and Cloud Storage come later. Farmer name and district come from the app until then.
- The app looks for answers every 10 seconds while it is open. Push messages come in Phase 5.
- The photo check limits (dark, bright, blurry, no leaf) are first estimates. Tune them with real field photos.
- "Less water" lowers both moisture limits by 10 points. This number is ours. An agriculture officer should check it.
- The trained model cannot measure how bad a disease is or where it is. "Moderate" and the marked area show only on the sample photos.

## Phase 3 – Right Crop (25 December 2026)

| Check | Result |
|---|---|
| Backend tests | 50 passed, 4 skipped (see below) |
| App tests | 305 passed (5 for the real crop service) |
| Simulated device → app → backend | Advice from device readings and from a soil report, crop detail, rotation plan and saving work |
| Saving a plan | The simulated device took the new watering target, 35–55% |
| Backend switched off | The app goes back and shows a clear message |
| Rain forecast from Open-Meteo | Works |

What is real: the ranking and rotation rules, and the fertilizer amounts (Department of Agriculture pages). What is not: no trained model. The app shows "Demo result".

### Not tested yet

- The training scripts from start to end. Windows Application Control blocks scikit-learn and SHAP on this PC, so 4 tests are skipped. Run them in Colab. Column checks and loading model files were tested.
- A real Firebase sign-in token, the Docker image and Cloud Run.

### To decide or check with the team

- Green gram: the design puts it first for Nuwara Eliya. The Department of Agriculture says it likes 25–35 °C and the dry and intermediate zones. The backend ranks it lower when the air is cool.
- The admin sample rules differ a little from the Department pages (potato pH 5.2–6.5 against 5.5–6.6, green gram 6.0–7.5 against 6–7, cabbage 6.0–7.5 against 6–6.5). The backend uses the Department values.
- Air temperature is one reading, so advice asked at noon can differ from advice at night. A daily average from the device history would be better.
- "Expected return" shows "–" in real mode. There is no price data.
- The design has no photos of potato, carrot, cabbage, leeks and tomato. The app shows a plant icon.
- The soil photo upload (F32) still shows sample values.

## Phase 2 – Device link (25 December 2026)

| Check | Result |
|---|---|
| Firmware rules, compiled from `rules.h` | 17 passed |
| Device simulator | 4 passed |
| App tests | 300 passed (12 for the real device service) |
| App's dummy rules against the ESP32 rules, 800 mixed steps | Same answers |
| ESP32 sketch in Wokwi | Compiles and runs. Sensors, ON, OFF, AUTO, TARGET, Wi-Fi and clock work |
| Secure connection from the ESP32 to Google | Works. Google answered and refused the empty test account, as expected |
| App → device → app with the simulator | Water now, countdown, Stop, probe fault and offline work |

Problems found and fixed by these tests: setup mode opened too early, and a wrong root certificate blocked the secure connection.

For Wokwi the files were joined into one, and nothing was saved in the team's project.

### Not tested yet

- A real ESP32 with real sensors, pump and calibration.
- The real Firebase database and the device's own account. There is no project yet.
- The device's setup Wi-Fi (F16) with a real phone. The app side was tested with the simulator.
- The device saving an hour of history to the cloud, and the backup pump timer.

### To do later

- F15: real QR camera scan (with the camera work in Phase 4).
- Linking a device to its owner needs the backend and sign-in (Phase 5).
- In live mode the greeting, date and field names on the home screen are still sample data.

## Phase 1 – Foundations (25 December 2026)

| Check | Result |
|---|---|
| `flutter analyze` on app and admin | No issues |
| App tests | 286 passed |
| Admin tests | 46 passed |
| Layout: 85 phone screens at 440×956, 360×640 and 390×844 with 130 % text | No overflow |
| Layout: 13 admin screens at 1280, 1440 and 1920 wide | No overflow |
| Text compared with Figma, 98 frames | 2,579 of 2,670 texts match. The rest are listed below |
| `USE_DUMMY=false` | Private screens go to sign-in in both apps |

The tests ran in Chrome, because Windows security on the build PC blocks `flutter_tester.exe`.

### Not tested yet

- On an Android phone or emulator, and no APK was built. The Android SDK licences are not accepted on this PC.
- On an iPhone. That needs a Mac with Xcode.
- The Firebase rules. Only the JSON files were checked for correct format. They must be tested in the Firebase emulator before real data is used.

### What is real and what is sample

| Real | Sample or simulated |
|---|---|
| Screens, navigation, form checks | All people, fields, payments, alerts and charts |
| Watering rules in Dart (40–60 %, 20 min run, 10 min rest) | Device readings and pump |
| Plan prices, yearly price, booking fee | Payments |
| Free plan limit of 5 leaf scans | Sign-in code |
| | Crop advice and leaf results (tagged "Demo result"), camera, QR scan, report photo reading |

### Differences from Figma, on purpose

- F08: "I am a soil officer" link added. Figma has no way from the farmer app to O02.
- F37: "Make a rotation plan" button added. Figma has no link to F38.
- F62: "Invite member" button is in the Figma Make version, not in the Figma frame.
- O13: "Sign out" added.
- F35: shows device readings without nitrogen. Figma shows the same soil report card on F35 and F36.
- F56: the label "Shown to Free plan users" is a design note, so it is left out.
- "Demo result", "Demo mode" and "Sample data" labels added, as the brief asks.
- A08: the certificate says it is a sample, instead of showing a made-up certificate number.
- A09, A11: the text boxes save plain text, so Bold, Italic and numbered list buttons are left out.

### To do later

- Free plan: 1 crop advice per season is not limited yet (Phase 5).
- One officer can have one booking per field in the current rules. Repeat bookings need a new ID format (Phase 6).

## Phase 8: Leaf Doctor training code (29 December 2026)

| Check | Result |
|---|---|
| Tests of the photo step, split, measuring, saved progress and notebook | 9 passed, 1 skipped here (no Pillow in the backend) and run by hand |
| Photo step on the real zips, 4 photos for each class | 86 of 86 classes found, no broken files |
| First training in Colab (T4 GPU, 20 rounds, about 75 minutes) | 93.0% on 8,981 unseen photos before export |
| Phone file as int8 | 63.7%: not good enough, not used. The export now uses float16 and stops if it loses more than 2% |

Tea and coffee can not be offered in the app: most of their LeafNet photos are copies, so tea has only a healthy class and coffee has no healthy class.
Phone file as float16: 92.8% on the same photos, and right in 95.4% of its sure answers (`ml/leaf/REPORT.md`).

## Phase 8: the trained Leaf Doctor in the app (30 December 2026)

| Check | Result |
|---|---|
| App tests | 393 passed |
| Model on the Android emulator, 228 photos that were not used in training (4 for each of 57 classes) | 218 right (95.6%). 219 sure answers, 215 of them right. About 0.4 seconds each |
| By hand: tomato leaf with late blight from the gallery | Tomato Late Blight, 99%, no demo tag |
| By hand: the same photo, but mango chosen | "We're not sure", no disease name |
| By hand: healthy potato leaf | Healthy, 99% |

Real: the model and its answers, in the phone app with `DUMMY_LEAF=false`.
Draft: the treatment steps. An agriculture officer must check `app/lib/services/leaf_diseases.dart` before farmers use them.
Different from Figma: the question "Which plant is it?" before the camera is new. The model compares only the diseases of that plant.
Different from the brief: float16 and not int8, because int8 lost too much accuracy.
Weak points: maize northern leaf blight is mixed with gray leaf spot, and potato pest damage with fungal disease.
Not tested: photos from a real field, a real phone, the live camera with this model.
