// AgriNex watering rules. Plain C++ with no Arduino code, so the same file runs
// on the ESP32 and in the tests and the simulator on a computer.
//
//  - Auto: pump ON below the minimum, OFF at the maximum.
//  - One run is never longer than 20 minutes. Then the pump rests for 10 minutes.
//  - "Water now" runs for the asked minutes (default 10), then goes back to auto.
//  - "Stop pump" keeps the pump off until auto or Water now is chosen.
//  - No trusted moisture reading = no watering.
//  - "Less water" (high fungal risk) lowers the target by 10 points until a set time, then ends by itself.
#pragma once
#include <stdint.h>

namespace agrinex {

enum Mode { MODE_AUTO = 0, MODE_MANUAL_ON = 1, MODE_MANUAL_OFF = 2 };

const uint32_t ONE_MINUTE = 60000UL;
const uint32_t MAX_RUN_MS = 20 * ONE_MINUTE;
const uint32_t REST_MS = 10 * ONE_MINUTE;
const int DEFAULT_WATER_MINUTES = 10;
const int LESS_WATER_POINTS = 10;
const uint64_t COMMAND_TOO_OLD_MS = 2 * 60000ULL;

// ---------- One command from the app ----------
struct Command {
  uint64_t ts = 0;        // server time in ms; a new value means a new command
  int mode = -1;          // -1 = not given
  int low = -1, high = -1;
  int minutes = DEFAULT_WATER_MINUTES;
  int lessHours = -1;     // -1 = not given, 0 = stop it, else 1 to 72
};

inline const char* findValue(const char* json, const char* key) {
  for (const char* p = json; *p; p++) {
    if (*p != '"') continue;
    const char *a = p + 1, *b = key;
    while (*b && *a == *b) { a++; b++; }
    if (*b || *a != '"') continue;
    a++;
    while (*a == ' ') a++;
    if (*a != ':') continue;
    a++;
    while (*a == ' ') a++;
    return a;
  }
  return nullptr;
}

inline bool readNumber(const char*& p, uint64_t& out) {
  while (*p == ' ' || *p == ',' || *p == '[') p++;
  if (*p < '0' || *p > '9') return false;
  out = 0;
  for (int digits = 0; *p >= '0' && *p <= '9'; p++) {
    if (++digits > 15) return false;
    out = out * 10 + (uint64_t)(*p - '0');
  }
  if (*p == '.') { p++; while (*p >= '0' && *p <= '9') p++; }
  return true;
}

inline bool startsWith(const char* p, const char* word) {
  while (*word) if (*p++ != *word++) return false;
  return true;
}

// Reads {"mode":"manual_on","target":[40,60],"waterMinutes":10,"ts":...}.
// Returns false when there is no usable command. Wrong values are ignored.
inline bool parseCommand(const char* json, Command& c) {
  c = Command();
  uint64_t n = 0, m = 0;
  const char* p = findValue(json, "ts");
  if (!p || !readNumber(p, n) || n == 0) return false;
  c.ts = n;
  if ((p = findValue(json, "mode"))) {
    if (startsWith(p, "\"auto\"")) c.mode = MODE_AUTO;
    else if (startsWith(p, "\"manual_on\"")) c.mode = MODE_MANUAL_ON;
    else if (startsWith(p, "\"manual_off\"")) c.mode = MODE_MANUAL_OFF;
  }
  if ((p = findValue(json, "target")) && *p == '[' && readNumber(p, n) && readNumber(p, m) && n < m && m <= 100) {
    c.low = (int)n;
    c.high = (int)m;
  }
  if ((p = findValue(json, "waterMinutes")) && readNumber(p, n) && n >= 1 && n <= 20) c.minutes = (int)n;
  if ((p = findValue(json, "lessHours")) && readNumber(p, n) && n <= 72) c.lessHours = (int)n;
  return true;
}

// ---------- The device's brain ----------
struct Device {
  // Settings (saved on the device)
  int low = 40, high = 60;
  int rawDry = 4095, rawWet = 0;
  float litresPerMinute = 3.5f;
  uint64_t lastCommand = 0;
  uint64_t lessUntil = 0;  // real time in ms, 0 = off

  // State
  Mode mode = MODE_AUTO;
  bool pump = false, resting = false;
  uint32_t startedAt = 0, restFrom = 0, manualFrom = 0, manualMs = DEFAULT_WATER_MINUTES * ONE_MINUTE;
  const char* why = "";
  bool less = false;

  // Moisture probe
  bool hasSample = false, badProbe = false, noChange = false;
  int raw = 0, rawAtStart = 0, rawStuck = 0;
  float moisture = 0, moistureAtStart = 0;

  // Counters
  float litresToday = 0, runLitres = 0;
  int runsToday = 0;
  uint32_t lastTick = 0;
  bool ticked = false;

  bool fault() const { return badProbe || noChange; }
  bool canWater() const { return hasSample && !fault(); }
  static int apart(int a, int b) { return a > b ? a - b : b - a; }

  // One moisture reading. `spread` = highest minus lowest of the quick samples:
  // a loose wire jumps around, a good probe does not.
  void sample(int newRaw, int spread) {
    raw = newRaw;
    int span = apart(rawDry, rawWet), low_ = rawDry < rawWet ? rawDry : rawWet, high_ = rawDry < rawWet ? rawWet : rawDry;
    int extra = span * 15 / 100;
    badProbe = span < 100 || raw <= 5 || raw >= 4090 || spread > 600 || raw < low_ - extra || raw > high_ + extra;
    if (noChange && apart(raw, rawStuck) >= 20) noChange = false;
    hasSample = true;
    if (badProbe) return;
    float pct = 100.0f * (float)(rawDry - raw) / (float)(rawDry - rawWet);
    moisture = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  }

  bool setTarget(int a, int b) {
    if (a < 0 || b > 100 || a >= b) return false;
    low = a;
    high = b;
    return true;
  }

  // Tell the device the real time, or 0 when it is not known: then it waters normally.
  void clock(uint64_t epochMs) { less = epochMs != 0 && epochMs < lessUntil; }
  int lower() const { return !less ? 0 : low - LESS_WATER_POINTS >= 5 ? LESS_WATER_POINTS : low > 5 ? low - 5 : 0; }
  int lowNow() const { return low - lower(); }
  int highNow() const { return high - lower(); }

  void setMode(Mode m, int minutes, uint32_t now) {
    mode = m;
    manualFrom = now;
    if (minutes < 1 || minutes > 20) minutes = DEFAULT_WATER_MINUTES;
    manualMs = (uint32_t)minutes * ONE_MINUTE;
    if (m != MODE_MANUAL_OFF) noChange = false;  // the farmer has checked the field
  }

  enum Applied { SAME, WAIT_FOR_CLOCK, TOO_OLD, DONE };

  // `epochMs` is the real time, or 0 when the device does not know it yet.
  // "Water now" is skipped when it is old, e.g. sent while the device was offline.
  Applied apply(const Command& c, uint64_t epochMs, uint32_t now) {
    if (c.ts == 0 || c.ts == lastCommand) return SAME;
    if (c.mode == MODE_MANUAL_ON && epochMs == 0) return WAIT_FOR_CLOCK;
    lastCommand = c.ts;
    if (c.low >= 0) setTarget(c.low, c.high);
    if (c.lessHours >= 0) { lessUntil = c.lessHours ? c.ts + (uint64_t)c.lessHours * 3600000ULL : 0; clock(epochMs); }
    if (c.mode < 0) return DONE;
    if (c.mode == MODE_MANUAL_ON && epochMs > c.ts + COMMAND_TOO_OLD_MS) return TOO_OLD;
    setMode((Mode)c.mode, c.minutes, now);
    return DONE;
  }

  void setPump(bool on, const char* reason, uint32_t now) {
    if (on == pump) return;
    pump = on;
    why = reason;
    if (!on) return;
    startedAt = now;
    runsToday++;
    runLitres = 0;
    moistureAtStart = moisture;
    rawAtStart = raw;
  }

  // Call this all the time. Returns true when the pump was switched.
  // Times are compared by subtraction, so it still works when millis() restarts after 49 days.
  bool tick(uint32_t now) {
    if (pump && ticked) {
      float used = (float)(now - lastTick) / (float)ONE_MINUTE * litresPerMinute;
      litresToday += used;
      runLitres += used;
    }
    lastTick = now;
    ticked = true;
    bool was = pump;
    decide(now);
    return pump != was;
  }

  void decide(uint32_t now) {
    if (resting && now - restFrom >= REST_MS) resting = false;

    // Safety first: no trusted reading means no watering.
    if (!canWater()) {
      setPump(false, "no moisture reading", now);
      if (mode == MODE_MANUAL_ON) mode = MODE_AUTO;
      return;
    }
    if (pump && now - startedAt >= MAX_RUN_MS) {
      setPump(false, "20 minute limit", now);
      resting = true;
      restFrom = now;
      // A full automatic run that changed nothing: the probe, the pipe or the water supply has a problem.
      if (mode == MODE_AUTO && apart(raw, rawAtStart) < 20) { noChange = true; rawStuck = raw; }
      if (mode == MODE_MANUAL_ON) mode = MODE_AUTO;
      return;
    }
    if (mode == MODE_MANUAL_ON) {
      if (resting) mode = MODE_AUTO;
      else if (now - manualFrom >= manualMs) { setPump(false, "Water now finished", now); mode = MODE_AUTO; }
      else setPump(true, "Water now", now);
      return;
    }
    if (mode == MODE_MANUAL_OFF) { setPump(false, "Stop pump", now); return; }
    if (!pump && !resting && moisture < (float)lowNow()) setPump(true, "soil below target", now);
    if (pump && moisture >= (float)highNow()) setPump(false, "soil at target", now);
  }

  // Time left before the pump stops by itself.
  uint32_t leftMs(uint32_t now) const {
    if (!pump) return 0;
    uint32_t ran = now - startedAt, left = ran >= MAX_RUN_MS ? 0 : MAX_RUN_MS - ran;
    if (mode == MODE_MANUAL_ON) {
      uint32_t used = now - manualFrom, manual = used >= manualMs ? 0 : manualMs - used;
      if (manual < left) left = manual;
    }
    return left;
  }

  void newDay() {
    litresToday = 0;
    runsToday = pump ? 1 : 0;
  }
};

inline const char* modeName(Mode m) { return m == MODE_AUTO ? "auto" : m == MODE_MANUAL_ON ? "manual_on" : "manual_off"; }

// pH from the two buffer readings (pH 7 and pH 4). Returns -1 when it cannot be trusted.
inline float phFrom(int raw, int rawPh7, int rawPh4) {
  if (raw <= 5 || raw >= 4090 || Device::apart(rawPh7, rawPh4) < 50) return -1;
  float v = 7.0f + (float)(raw - rawPh7) * 3.0f / (float)(rawPh7 - rawPh4);
  return v < 0 || v > 14 ? -1 : v;
}

// ---------- One hour of history ----------
struct PumpRun { uint32_t start; uint16_t seconds; float litres; bool manual; };
struct Hour { uint32_t start = 0; float moisture = 0, ph = 0, soilT = 0, airT = 0, hum = 0, litres = 0; uint16_t nMoisture = 0, nPh = 0, nSoilT = 0, nAirT = 0, nHum = 0; uint8_t nRuns = 0; PumpRun runs[4]; };

}  // namespace agrinex
