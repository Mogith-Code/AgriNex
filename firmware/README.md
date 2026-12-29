# AgriNex field device

| File | What it is |
|---|---|
| `agrinex-device/rules.h` | All pump decisions. Plain C++, also used by the tests and the simulator |
| `agrinex-device/sketch.ino` | ESP32 program: sensors, relay, Wi-Fi, cloud |
| `agrinex-device/certs.h` | Public Google certificates for a safe connection |
| `agrinex-device/secrets.example.h` | Copy to `secrets.h` (git-ignored) and fill in |
| `agrinex-device/diagram.json`, `libraries.txt` | Wokwi circuit and libraries |
| `test/` | Rule tests |

## Run it in Wokwi

Open the team's Wokwi project and replace `sketch.ino` and `diagram.json`. Add new files `rules.h` and `certs.h` with the same content.

Commands in the serial box: `ON`, `OFF`, `AUTO`, `TARGET 40 60`, `INTERVAL 300`, `CAL DRY`, `CAL WET`, `CAL PH7`, `CAL PH4`, `SETUP`, `JSON`.

## On the real device

1. Put a 100 kΩ resistor between GPIO34 and GND. A cut probe cable then reads 0 and the device sees the fault.
2. Hold the moisture probe in dry air, send `CAL DRY`. Put it in water, send `CAL WET`.
3. Put the pH probe in the pH 7 buffer, send `CAL PH7`. Then in pH 4, send `CAL PH4`.
4. Send `INTERVAL 300` to read every 5 minutes. While the pump runs it still reads every 10 seconds.
5. Measure the pump and change `litresPerMinute` in `rules.h` (now 3.5).
6. Hold the BOOT button for 3 seconds to change the Wi-Fi.

## Safety

- One run is 20 minutes at most, then 10 minutes rest. Water now cannot skip this.
- No trusted moisture reading = no watering.
- A full automatic run that does not change the moisture pauses watering (probe, pipe or water problem).
- Water now is skipped when it is more than 2 minutes old, so an old command cannot start the pump later.
- A second timer switches the relay off if the program hangs.

## Messages

`/devices/{id}/live` has the fields of the brief, plus: `leftSec`, `runLitres`, `runFrom` (moisture at the start of the run), `resting`, `cmd` (time of the last handled command), `rssi`, `firmware`, `lessUntil` (only while it waters less). A sensor without a reading is left out.
`/devices/{id}/commands`: `mode`, `target`, `waterMinutes`, `lessHours` (0–72, water less for this long: both moisture limits go down by 10 points; 0 ends it), `ts` (server time). The device acts only on a new `ts`.
`/devices/{id}/history/{ts}`: hourly averages, `litres` and `runs`.

## Tests

```powershell
python firmware/test/build.py
```
```powershell
node --test firmware/test/rules.test.mjs
```
After a change in `rules.h` also run `node firmware/test/make_trace.mjs`. The app test then checks that the app's dummy device still gives the same answers.
