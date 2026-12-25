# AgriNex – build brief for Claude Code

Put this file at the root of the repo as `CLAUDE.md`. It is the single source of truth for building the AgriNex prototype. Read it fully before writing code. When something here conflicts with the Figma design, follow the design for UI and this file for logic, then flag the conflict.

---

## 1. What we are building

**AgriNex – Smart Crop Recommendation System.** "Right crop, right water, healthy leaves."

AgriNex is a farmer app with a low-cost IoT field device, built for small-scale farmers in Sri Lanka. It answers the farmer's three questions:

1. "What should I plant next?" → **Right Crop**: soil-based crop and fertilizer advice, plus a rotation plan.
2. "When should I water?" → **Smart Watering** and **Live Monitoring**: the ESP32 device waters automatically by soil moisture.
3. "What is wrong with these leaves?" → **Leaf Doctor**: a phone-camera AI that names the disease and gives treatment steps.

It works **with a device** (Smart Farm plan: live data and automatic watering) or **without a device** (soil officer visit or a HORDI soil test report, typed in or photographed).

- **Team:** Creonyx, Sabaragamuwa University of Sri Lanka.
- **Context:** INNOVA finalist (IEEE Computer Society, Wayamba University). We must show a **working prototype** at the finale.
- **Language:** English only for now.

## 2. Links

| What | Link |
|---|---|
| Figma design (source of truth for UI, 96 screens + components + clickable prototype) | https://www.figma.com/design/twKB6jt28PnMGWSi1js8Bq/AgriNex |
| Figma Make version (React code of the same screens) | https://www.figma.com/make/oM6K3jMhMvoUDB4cUMMp2p/AgriNex-Design-System |
| Published Make site (live preview, one route per screen) | https://above-show-84942215.figma.site |
| Wokwi device simulation | https://wokwi.com/projects/484038910717895681 |
| Firmware files (updated) | `firmware/agrinex-device/sketch.ino`, `firmware/agrinex-device/diagram.json` (copy from the team) |

### What is in the repo at the start

- `assets/proposal/` – the INNOVA proposal deck (AgriNex). Read it for the problem, users, features, business model and architecture. Where it and this file disagree, this file wins.
- `assets/brand/` – AgriNex logo files (full logo and icon mark). Use these in the app, the admin panel and the launcher icon. Do not redraw the logo.
- **No datasets.** The datasets will be added later, after the app, backend and firmware are finished (see section 11).

### Figma MCP (connected)

The Figma MCP server is connected in this environment. Use it while building:
- Read each screen by its frame name, e.g. `F19 · Home dashboard`, `O04 · Officer home`, `A03 · Dashboard`, from the design file above (pages: Farmer, Soil Officer, Admin, Components).
- Read the **Components** page for the shared parts and the **variables** (`AgriNex · Color`, `AgriNex · Size`, `AgriNex · Prototype state`) for exact values.
- Read the prototype links on each screen to know where every button goes.
- Export icons and the leaf, crop and people photos from the frames for app assets.
- Before building a screen, fetch its design context and screenshot. After building, compare your screen against it.
- Never edit the Figma file unless the team asks.

## 3. Users and roles

| Role | App | Can do |
|---|---|---|
| **Farmer** | Flutter mobile app | Sign up with phone OTP; set up profile; choose plan and pay; link a device by QR; see live data; control watering; get crop and fertilizer advice; save rotation plans; request a soil test (officer or HORDI); upload a soil report; use Leaf Doctor; ask an expert; see notifications, payments and receipts |
| **Soil officer** | Same Flutter app, officer role | Sign up (needs admin approval); see and accept test requests; see visits; upload soil reports to a farmer; see earnings; keep a verified profile |
| **Admin** | Flutter Web admin panel | Approve officers; monitor farmers and devices; review low-confidence Leaf Doctor scans; manage plans, prices and payments; edit crop rules and advice text; send broadcast alerts; manage admin users and roles; view audit log |

Demo people (team names, used as sample data only):

- Farmers: **Mogith Chandrakumar** (main, Nuwara Eliya, Field 1 potato 1 acre + Home garden 0.2 acre, Smart Farm plan, device AGX-2041), **Asvinitha Thevaraja** (Soil Report plan, Kandapola), **Rubashalini Rubarajan** (Smart Farm, Nanu Oya).
- Soil officer: **Renujaan Ravichandran** (Nuwara Eliya and Kandapola, visit fee LKR 1,500, rating 4.8).
- Super admin: **Mathujan Vimalaraja**.

Do not put the team name "Creonyx" inside the product UI.

## 4. Tech stack (fixed, from the proposal)

| Layer | Tools |
|---|---|
| Mobile app | Flutter (Dart), Android first. iOS-style visual design (Cupertino look) but built and demoed on Android unless told otherwise |
| Admin panel | Flutter Web |
| On-device AI | TensorFlow Lite (Leaf Doctor) |
| Backend | Python FastAPI on Google Cloud Run |
| Auth | Firebase Authentication, phone OTP (use Firebase test phone numbers until the Blaze plan is on) |
| Database | Cloud Firestore (users, plans, reports, scans, bookings, payments, rules); Firebase Realtime Database (live sensor data and device commands) |
| Files | Firebase Cloud Storage (leaf photos, soil report photos, officer certificates) |
| Push | Firebase Cloud Messaging |
| ML | pandas, NumPy, scikit-learn, XGBoost, LightGBM, SHAP, TensorFlow/Keras; trained on Google Colab |
| IoT | ESP32 DevKit, Arduino C++, sensors: capacitive soil moisture (GPIO34), pH module (GPIO32), DHT22 (GPIO4), DS18B20 (GPIO15, 4.7 kΩ pull-up), relay + pump (GPIO26) |
| Payments | PayHere (sandbox first) |
| Weather | Open-Meteo API (rainfall forecast by farm location) |
| Tools | GitHub, Postman |

## 5. Repo layout (create this)

```
/app                Flutter app (farmer + officer roles)  – package: lk.agrinex.app
/admin              Flutter Web admin panel
/backend            FastAPI service (Dockerfile for Cloud Run)
/assets
  /proposal         INNOVA proposal deck (given by the team)
  /brand            AgriNex logo + icon (given by the team)
/ml
  /crop             training notebooks/scripts (written now, run later)
  /watering
  /leaf             CNN training + TFLite export (written now, run later)
  /samples          tiny sample files with the right columns (created now, see section 11)
  /models           exported model files (empty until training)
  /data             (git-ignored) full datasets – added by the team at the end
/firmware/agrinex-device   ESP32 sketch + Wokwi diagram
/firebase           firestore.rules, database.rules.json, storage.rules, indexes
/docs               architecture notes, API docs, test log
CLAUDE.md           this file
```

## 6. Design system (from Figma)

Use these tokens. They exist in Figma as variables (`AgriNex · Color`, `AgriNex · Size`).

**Colours**

| Token | Hex | Use |
|---|---|---|
| forest / ink | `#16402A` | Primary buttons, headings, main text |
| teal | `#12808F` | Sensor icons, links, info |
| lime | `#B4F03C` | Accent, active admin menu, "on" chip |
| mid | `#0E8F63` | Toggle on, success ticks |
| bg | `#F6FAF4` | Screen background |
| surface | `#FFFFFF` | Cards |
| tint-green | `#E3EFDD` | Secondary buttons, soft tiles |
| line | `#DDE7DA` | Borders, dividers |
| field border | `#C9D6C5` | Input borders |
| ink2 | `#5F6B63` | Secondary text |
| warn | `#F2A93B` · danger `#D9534F` | Raw status colours |
| Status chips | good `#E1F3EA`/`#0A6544`, warn `#FDF1DC`/`#7A4F08`, danger `#FBE7E6`/`#A3302C`, info `#E0F0F2`/`#0C5A65`, neutral `#EDF1EC`/`#46524A`, on `#B4F03C`/`#16402A` | Always an icon + a word, never colour alone |

**Type (Inter everywhere)**

| Style | Size / line | Weight |
|---|---|---|
| Large title | 34 / 41 | Bold |
| Title 1 | 28 / 34 | Bold |
| Title 2 | 22 / 28 | Bold |
| Title 3 | 20 / 25 | Semibold |
| Headline | 17 / 22 | Semibold |
| Body | 17 / 22 | Regular |
| Subhead | 15 / 20 | Regular |
| Footnote | 13 / 18 | Regular |
| Caption | 12 / 16 | Regular |

Admin: display 32/40 bold, h1 24/32, h2 20/28, h3 18/24, small 14/20, button 16/24 semibold.

**Layout**
- Phone frame 440 × 956.
- Status bar 54, nav bar 44 (back chevron 8 px from left, centred title), large title 34 at x = 20.
- Tab bar 83 (49 items + home indicator area).
- Side margins 20.
- Buttons 52 tall, radius 14, full width. Cards radius 16, controls radius 12. Touch targets ≥ 44.
- Admin: 1440 wide, sidebar 244, top bar 76, content padding 28.

**Components to build once and reuse:** StatusBar-safe area, NavBar, LargeTitle, TabBar (farmer: Home, Crops, Water, Leaf Doctor, Profile; officer: Home, Visits, Reports, Earnings, Profile), Button (primary, secondary, destructive, text, light), StatusChip, Toggle, Segmented, Card, Group/Row (iOS inset list), KV row, Note, Field (with unit, prefix, help, error), Choice card, Hero, Avatar, MapTile, OTP boxes, Alert dialog, StepBar.

Icons: the custom stroke icon set in the Make source (`src/icons.tsx`). Export to SVG and use `flutter_svg`.

## 7. Screens (96) – build in this priority

Screen IDs match the Figma frame names. **P1 = must work live at the demo**; P2 = should work; P3 = can stay as UI with sample data.

**Farmer – onboarding and setup**
- F01 Splash (P1)
- F02–F04 Onboarding (P2)
- F05 Register (P1)
- F06–F07 Verify phone + error (P1)
- F08 Sign in (P1)
- F09 Profile setup (P1)
- F10 Choose plan (P2)
- F11 Payment (P2)
- F12–F13 Payment success / failed (P2)
- F14 Choose path, device or not (P1)
- F15 Scan QR (P1)
- F16 Connect Wi-Fi (P2)
- F17 Name field (P1)
- F18 Device connected (P1)

**Farmer – home and watering**
- F19 Home dashboard (P1)
- F20 Home without a device (P2)
- F21 Live monitoring (P1)
- F22 Pump history (P2)
- F23 Smart watering settings (P1)
- F24 Water-now confirm (P1)
- F25 Pump running (P1)
- F26 Device details (P2)
- F26B Remove alert (P3)
- F27 Sensor fault (P2)
- F28 Device offline (P2)

**Farmer – Right Crop**
- F29 Start (P1)
- F30 Choose report method (P1)
- F31 Type values (P1)
- F32 Photo upload (P3)
- F33 Check and save (P1)
- F34 Analysing (P1)
- F35 Results from device (P1)
- F36 Results with soil report (P1)
- F37 Crop detail (P1)
- F38 Rotation plan (P2)
- F39 My plans (P2)
- F40 Get a soil test (P2)
- F41 Soil officers (P2)
- F42 Book officer (P2)
- F43 Booking confirmed (P2)
- F44 HORDI guide (P3)
- F45 Report received (P2)

**Farmer – Leaf Doctor**
- F46 Home (P1)
- F47 Camera (P1)
- F48 Photo check (P1)
- F49 Analysing (P1)
- F50 Disease found (P1)
- F51 Healthy (P1)
- F52 Low confidence (P1)
- F53 Expert request sent (P2)
- F54 Expert answer (P2)
- F55 Scan history (P2)
- F56 Scan limit, Free plan (P2)

**Farmer – account**
- F57 Notifications (P2)
- F58 Profile (P1)
- F59 Fields and devices (P2)
- F60 My plan (P2)
- F60B Cancel alert (P3)
- F61 Change plan (P2)
- F62 Farmer Group dashboard (P3)
- F63 Payment history (P2)
- F64 Receipt (P2)
- F65 Help (P3)
- F66 Settings (P2)
- F67–F70 No internet / No crop plans / No scans / Error (P2)

**Soil officer**
- O01 Sign-up (P2)
- O02 Sign in (P1)
- O03 Waiting approval (P2)
- O04 Home (P1)
- O05 Notifications (P3)
- O06 Request detail (P1)
- O07 Upcoming visits (P2)
- O08 Upload soil report (P1)
- O09 Report sent (P1)
- O10 Reports (P2)
- O11 Reports empty (P3)
- O12 Earnings (P3)
- O13 Profile (P3)

**Admin web**
- A01 Login (P1)
- A02 Forgot password (P3)
- A03 Dashboard (P2)
- A04 Farmers (P1)
- A05 Farmer drawer (P2)
- A06 Devices (P1)
- A07 Device detail (P2)
- A08 Soil officers + approve (P1)
- A09 Leaf Doctor review (P2)
- A10 Plans & payments (P3)
- A11 Crop rules (P2)
- A12 Broadcast alerts (P3)
- A13 Settings (P3)

Navigation must match the Figma prototype links (tab bars, back, every button). Every screen needs loading, empty and error handling where data is fetched.

## 8. Business rules (keep exactly)

**Plans (LKR per month)**

| Plan | Price | Includes |
|---|---|---|
| Free | 0 | Registration, 5 Leaf Doctor scans a month, 1 crop advice per season |
| Soil Report | 150 | Unlimited crop and fertilizer advice, report upload, unlimited Leaf Doctor |
| Smart Farm | 1,500 | Everything in Soil Report + rented device for one field, live monitoring, automatic watering, alerts |
| Farmer Group | 1,000 | Soil Report plan for up to 10 members (LKR 100 per farmer) + shared group dashboard |

**Other rules**
- Yearly plan = 12 months for the price of 10.
- Soil officer booking: farmer pays visit fee (officer sets it, default LKR 1,500) + **LKR 100 AgriNex booking fee**. The officer keeps the visit fee.
- HORDI soil test: Rs 290 per sample, about 3 weeks.
- Free-plan scan counter resets on the 1st of each month.
- Features locked without a device: Smart Watering and Live Monitoring. Show a lock and the text "Needs a device".

**Watering (must match firmware)**
- Default potato moisture target **40–60 %**. Pump ON below min, OFF at max (hysteresis).
- **Max pump run 20 min**, then a 10-minute rest.
- Manual "Water now" (default 10 min) and "Stop pump" from the app.
- Rules run on the ESP32, so watering continues without internet.
- If the moisture sensor has no reading → pause watering and show F27 sensor fault.

**Crop advice**
- Rank crops by model score ("soil match %"), then apply rotation rules: exclude the **same family as the last crop** for 2 seasons. Example: after potato (Solanaceae) avoid tomato, chilli, brinjal.
- Show the top 3 with reasons (from SHAP + rules) and a "Crops to avoid" card.
- Season selector: Yala / Maha.
- Crop rules (family, moisture range, pH range, avoid-after, notes, fertilizer text) are editable by admin (A11) and stored in Firestore `cropRules`.

**Leaf Doctor**
- Runs on the phone (TFLite, no internet needed).
- Confidence ≥ 60 % → result screen (F50 disease or F51 healthy).
- Below 60 % → F52 "We're not sure", showing the top 2 guesses and an "Ask an expert" option. These scans appear in admin A09 for review; the admin's answer appears as F54.
- If humidity ≥ 75 % and a fungal disease is found → show the "High fungal risk" card. The toggle reduces watering for 2 days.

## 9. Data model

**Firestore collections**
- `users/{uid}`: role (`farmer` | `officer` | `admin`), name, phone, district, landAcres, mainCrops[], lastCrop, plan, planRenewsAt, groupId?, fcmTokens[]
- `fields/{fieldId}`: ownerUid, name, crop, sizeAcres, location {lat,lng}, deviceId?
- `devices/{deviceId}`: ownerUid, fieldId, firmware, online, lastSeen, wifiRssi
- `soilReports/{id}`: fieldId, ownerUid, source (`officer` | `hordi` | `manual`), N, P, K (kg/ha), pH, EC (dS/m), testDate, lab, officerUid?, photoUrl?
- `recommendations/{id}`: fieldId, season, inputs, results [{crop, score, reasons[]}], avoid[], createdAt
- `cropPlans/{id}`: fieldId, seasons [{season, crop, reason}], active
- `scans/{id}`: ownerUid, fieldId, photoUrl, prediction, confidence, top2, status (`saved` | `watching` | `expert` | `treated`), expertAnswer?
- `bookings/{id}`: farmerUid, officerUid, fieldId, date, time, visitFee, bookingFee, status
- `officers/{uid}`: districts[], qualification, certificateUrl, visitFee, status (`pending` | `active` | `rejected`), rating, reviews
- `payments/{id}`: uid, plan, amount, status, payhereRef, period, receiptNo
- `alerts/{id}`: title, type, message, target, sentAt, reached, opened
- `notifications/{uid}/items/{id}`
- `cropRules/{crop}`
- `auditLog/{id}`

**Realtime Database (device ↔ app)**
- `/devices/{deviceId}/live`: written by firmware every ~10 s. Fields: `moisture`, `ph`, `soilTemp`, `airTemp`, `humidity`, `pump`, `mode`, `litresToday`, `pumpRuns`, `fault`, `target: [min,max]`, `ts`. This matches `sendReadings()` in the sketch.
- `/devices/{deviceId}/commands`: written by the app. Fields: `mode: auto|manual_on|manual_off`, `target: [min,max]`, `waterMinutes`. The firmware must poll and apply this. Today it uses serial commands `ON` / `OFF` / `AUTO` / `TARGET a b`; replace them with this path.
- `/devices/{deviceId}/history/{ts}`: hourly summary for charts.

Write security rules per role. A farmer can only read and write their own data. Officers can read only farmers who booked them. Admin has full access via custom claims.

## 10. Backend API (FastAPI)

- `POST /v1/recommend/crop` – body: `{fieldId, season, lastCrop, readings?, soilReportId?}` → ranked crops with score, reasons, avoid list. Two models: **with NPK** (soil report) and **sensors only**.
- `POST /v1/recommend/fertilizer` – body: `{crop, N, P, K, moisture, soilType?}` → schedule (before planting / at planting / after 3 weeks, product, kg per acre).
- `POST /v1/watering/advice` (optional) – watering classifier output to adjust targets.
- `GET /v1/weather?lat&lng` – Open-Meteo rainfall proxy with caching.
- `POST /v1/payments/payhere/notify` – PayHere server notification. Verify `md5sig` with the merchant secret from env, then update `payments` and the user's plan.
- `POST /v1/admin/broadcast` – sends FCM to a target (all, a district or a plan). Admin only.
- Auth: verify the Firebase ID token on every request. Check the role from custom claims.
- Provide OpenAPI docs and a Postman collection in `/docs`.

## 11. Machine learning

### Datasets arrive LAST

The datasets are **not** in the repo now. The team will add them only **after** the app, admin panel, backend and firmware are finished. Until then:

1. **Build everything around a model interface, not a model.**
   - Backend: one `CropModel`, `FertilizerModel` and `WateringModel` interface, each with a `predict()`.
   - App: one `LeafDoctorClassifier` interface.
2. **Use clearly labelled stand-ins** so every screen works end to end now:
   - **Crop:** a rule-based ranker using the admin `cropRules` (moisture range, pH range, family/rotation rules). Score = how well the readings fit each crop's ranges.
   - **Fertilizer:** fixed schedules per crop from `cropRules` text.
   - **Watering:** the same threshold rules as the firmware.
   - **Leaf Doctor:** a dev-mode classifier that returns a fixed result for the sample leaf photos in the app assets, so F50 / F51 / F52 can all be demoed.
   - Every stand-in returns `"source": "rules"` or `"source": "demo"`. The app shows a small "Demo result" tag when it is not a trained model.
3. **Write the training code now, but do not run it.**
   - Write notebooks/scripts in `ml/crop`, `ml/watering` and `ml/leaf` that read from `ml/data/<dataset-folder>/` (local) or `/content/drive/MyDrive/AgriNex/datasets/<dataset-folder>/` (Google Colab with Drive mounted). Make the path a single setting at the top.
   - They must export to `ml/models/` in the exact format the backend and app load: `crop_full.joblib`, `crop_sensors.joblib`, `fertilizer.joblib`, `watering.joblib`, `leaf_doctor.tflite`, `labels.txt`.
4. **Create tiny samples in `ml/samples/`.** Add a few made-up rows with the **real column names** listed below, so the training code can be smoke-tested. Mark them `SAMPLE – not real data`.
5. **When the datasets arrive:**
   - The team puts them in Google Drive and runs the notebooks in Colab (free GPU), or places them in `ml/data/`.
   - Copy the exported files into `ml/models/`.
   - Switch the backend and app from stand-in to model with one config flag: `MODEL_SOURCE=trained`.
   - Then write the real metrics report.

Do not fake data, metrics or model results at any point.

Expected dataset folders and columns. Check these against the real files when they arrive and adjust the loaders.

| Folder | Key columns / content |
|---|---|
| `crop-recommendation/` | N, P, K, temperature, humidity, ph, rainfall, label |
| `fertilizer-recommendation/` | Temperature, Humidity, Moisture, Soil Type, Crop Type, Nitrogen, Potassium, Phosphorous, Fertilizer Name |
| `soil-parameters-north-gujarat/` | pH, EC, N, P, K, moisture, temperature, humus (2,073 rows) |
| `aquaintel-telemetry/` | soil moisture, DS18B20 temperature, pump state, irrigation label (3,886 rows) |
| `soil-fertility-iot-bangladesh/` | soil moisture, soil temperature, pH, N, P, K, soil quality index |
| `potato-disease/` | images in class folders: early blight, late blight, fungi, pest, virus, healthy |
| `leafnet/` | images + symptom text, 22 crops, 97 classes (use the potato and other relevant classes) |
| `mobile-camera-denoising/` | 4,000 clean + 4,000 noisy leaf images |

All datasets are from **IEEE DataPort**.

| Model | Datasets | Approach | Output |
|---|---|---|---|
| Crop recommendation | Crop Recommendation (DOI 10.21227/12nr-fe03); Soil-Parameters North Gujarat (10.21227/nhdx-sm58) for range checks | Clean, unify units, scale; compare Random Forest, XGBoost, LightGBM; train **two versions**: full (N,P,K,temp,humidity,pH,rainfall) and **sensors-only** (temp, humidity, pH, moisture, rainfall); SHAP for reasons | `crop_full.joblib`, `crop_sensors.joblib` + metrics report |
| Fertilizer | Soil Fertility Data for Fertilizer Recommendation (10.21227/dbq2-5125) | Classifier on temp, humidity, moisture, soil type, crop, N, P, K | `fertilizer.joblib` |
| Watering | AquaIntel IoT telemetry (10.21227/tt8w-qh19); Soil Fertility IoT Bangladesh (10.21227/kpyp-ky32) | Random Forest on moisture, soil temp → needs water; use to sanity-check the 40–60 % targets | `watering.joblib` |
| Leaf Doctor | Potato Disease Classification (10.21227/n3ce-a694); LeafNet (10.21227/epxf-hr31); Mobile Camera Denoising (10.21227/nh6q-mb92) | Transfer learning, MobileNetV3 or EfficientNet-Lite; train on clean + noisy photos; export **TFLite int8**; ship `labels.txt` | `leaf_doctor.tflite` |

Important notes:
- The Crop Recommendation dataset is Indian and has **no potato**. Its labels include mungbean (= green gram), kidneybeans (= beans) and maize. Map labels to local names. Potato and other local crops come from the admin crop rules, not the model. Document this limitation honestly.
- Demo disease classes (minimum): Potato Early Blight, Potato Late Blight, Healthy. Add more (leaf spot, powdery mildew, bacterial wilt) only if the data supports them.
- Report real metrics: accuracy, F1, confusion matrix on a held-out test set. Write them to `ml/*/REPORT.md`. Never invent numbers for slides.

## 12. Firmware

- Start from the team's `sketch.ino` (already tested in Wokwi: compiles, Wi-Fi connects, ON/AUTO commands work, litres counter works).
- **Next tasks:**
  1. Read `/devices/{id}/commands` from the Realtime Database and apply them.
  2. Store moisture and pH calibration values in NVS (Preferences). Values to be measured on the real sensors: raw dry, raw wet, pH 4 and pH 7 buffer readings.
  3. Detect a moisture probe fault (reading stuck at a rail or not changing) → pause watering and set `fault`.
  4. Make the real reading interval configurable (5 minutes in the field).
  5. Store Wi-Fi credentials via the QR/BLE or SoftAP provisioning used in F15–F16 (simple SoftAP is fine for the demo).
- Keep the safety rules on the device. The app only sends targets and commands.

## 13. Build order (phases)

1. **Foundations**
   - Repos, Firebase project wiring, Flutter theme with the tokens above, shared components, routing for all screens with sample data.
   - Firestore and RTDB rules.
2. **Device link**
   - Firmware → RTDB live data.
   - App F19/F21 show live values.
   - F23–F25 send commands. Pump on/off works end to end.
3. **Right Crop with the rule-based stand-in**
   - FastAPI endpoints behind the model interface.
   - F29–F37 working with device readings and typed soil reports.
4. **Leaf Doctor with the demo classifier**
   - Camera, photo check, result screens F46–F52.
   - Expert flow F53/F54 via admin A09.
   - TFLite loading code ready, waiting for the trained file.
5. **Accounts**
   - Phone OTP (test numbers), profile, plans.
   - PayHere sandbox for F10–F13.
   - Notifications via FCM.
6. **Officer and admin**
   - O02, O04, O06, O08, O09.
   - A01, A04, A06, A08, A11.
7. **Hardening for the demo**
   - Empty, error and offline states.
   - Seed script with the demo people.
   - Test log.
   - APK build.
8. **Training (last, when the team adds the datasets)**
   - Run the notebooks in Colab or locally and export to `ml/models/`.
   - Switch `MODEL_SOURCE=trained`.
   - Re-test F29–F37 and F46–F52.
   - Write `ml/*/REPORT.md` with real metrics.

At the end of each phase: run tests, update `docs/TEST-LOG.md`, and list what is real and what is sample data.

## 14. Rules for Claude Code

- Ask before adding a new paid service or changing the stack.
- **Secrets:** never commit them. Use `.env` (git-ignored) and `--dart-define` for Flutter. Firebase config files go in the app as normal, but service account keys and the PayHere secret never go in the repo.
- Keep sample data clearly in `seed/` and label it as sample in admin views.
- Match the Figma design closely: spacing, sizes, copy text exactly as on the screens.
- Write widget tests for core components and unit tests for the watering rules, crop ranking + rotation filter, and the PayHere signature check.
- Commit in small steps with clear messages. Do not push to `main` without the team's okay; use feature branches.
- Keep answers and docs in simple English.

## 15. Open decisions (confirm with the team)

- Demo date and the exact P1 list.
- Android only, or iOS too (needs a Mac + Apple developer account).
- Who owns app / backend / ML / IoT.
- Firebase plan (Blaze needed for real SMS OTP).
- Whether the soil report photo upload (F32) needs real OCR, or is shown with sample values.
- When the datasets will be handed over, and whether training runs in Colab (recommended) or locally.
