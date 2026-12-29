// AgriNex field device - ESP32 (works on real hardware and in Wokwi)
// Pins: GPIO34 soil moisture | GPIO32 soil pH | GPIO4 DHT22 | GPIO15 DS18B20 | GPIO26 relay (pump) | GPIO0 BOOT button
//
// The pump decisions are in rules.h. This file reads the sensors, switches the relay
// and talks to the app through the Firebase Realtime Database:
//   writes /devices/{id}/live, /devices/{id}/history/{ts}
//   reads  /devices/{id}/commands
// Watering keeps working without internet.

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <WebServer.h>
#include <Preferences.h>
#include <DHT.h>
#include <OneWire.h>
#include <DallasTemperature.h>
#include <esp_timer.h>
#include <time.h>
#include "rules.h"
#include "certs.h"
#if __has_include("secrets.h")
#include "secrets.h"
#endif

// ---------- Settings ----------
#define DEVICE_ID "AGX-2041"
#define FIRMWARE  "2.1.0"
#ifndef FIREBASE_URL
#define FIREBASE_URL ""        // empty = no cloud, watering only
#define FIREBASE_KEY ""
#define DEVICE_EMAIL ""
#define DEVICE_PASSWORD ""
#endif
#ifndef SETUP_PASSWORD
#define SETUP_PASSWORD "agrinex-demo"  // demo only; real devices set their own in secrets.h
#endif
#define FIRST_WIFI "Wokwi-GUEST"       // used until a Wi-Fi is saved

#define SOIL_PIN   34
#define PH_PIN     32
#define DHT_PIN    4
#define DS_PIN     15
#define RELAY_PIN  26
#define BUTTON_PIN 0

const uint32_t SEND_MS = 10000, POLL_MS = 3000, BUSY_SAMPLE_MS = 10000;
const long SRI_LANKA = 19800;  // +5:30 in seconds

using namespace agrinex;

DHT dht(DHT_PIN, DHT22);
OneWire oneWire(DS_PIN);
DallasTemperature ds(&oneWire);
Preferences prefs;
WebServer web(80);
Device dev;

int rawPh = 0, rawPh7 = 2048, rawPh4 = 1170;  // replaced by CAL PH7 and CAL PH4 on the real probe
uint32_t sampleMs = 2000;                      // 2 s for the demo; "INTERVAL 300" = 5 minutes in the field
float ph = -1, airT = NAN, hum = NAN, soilT = NAN;
uint32_t lastSample = 0, lastSend = 0, lastPoll = 0, lastWifiTry = 0, wifiLostAt = 0, buttonFrom = 0;
bool sampled = false, sendNow = true, setupMode = false, clockAsked = false, countersLoaded = false;
long today = -1;
String wifiName, wifiPass;

// A saved time. Zero means "not set", so it is never zero.
uint32_t stamp(uint32_t now) { return now ? now : 1; }

// ---------- Clock ----------
time_t clockNow() { time_t t = time(nullptr); return t > 1700000000 ? t : 0; }
uint64_t clockMs() { return (uint64_t)clockNow() * 1000ULL; }

// ---------- Pump ----------
// Backup stop: if the program ever hangs while the pump is on, this timer still
// switches the relay off and restarts the device.
esp_timer_handle_t backupStop;
void onBackupStop(void*) { digitalWrite(RELAY_PIN, LOW); esp_restart(); }

void saveCounters() {
  if (today < 0) return;
  prefs.putLong("day", today);
  prefs.putFloat("litres", dev.litresToday);
  prefs.putInt("runs", dev.runsToday);
}

// ---------- Hourly history (kept for a day when there is no internet) ----------
Hour hour, waiting[24];
int waitingCount = 0;
uint32_t runStartedAt = 0;
bool runManual = false;

void add(float v, float& sum, uint16_t& n) { if (!isnan(v) && v >= 0 && n < 65000) { sum += v; n++; } }

void addToHour() {
  time_t t = clockNow();
  if (!t) return;
  uint32_t start = t - t % 3600;
  if (hour.start && hour.start != start) {
    if (waitingCount == 24) { for (int i = 1; i < 24; i++) waiting[i - 1] = waiting[i]; waitingCount--; }
    waiting[waitingCount++] = hour;
    hour = Hour();
  }
  hour.start = start;
  if (dev.canWater()) add(dev.moisture, hour.moisture, hour.nMoisture);
  add(ph, hour.ph, hour.nPh);
  add(soilT, hour.soilT, hour.nSoilT);
  add(airT, hour.airT, hour.nAirT);
  add(hum, hour.hum, hour.nHum);
}

void pumpSwitched() {
  digitalWrite(RELAY_PIN, dev.pump ? HIGH : LOW);
  Serial.printf(">> Pump %s (%s)\n", dev.pump ? "ON" : "OFF", dev.why);
  sendNow = true;
  if (dev.pump) {
    esp_timer_start_once(backupStop, (uint64_t)(MAX_RUN_MS + 60000) * 1000ULL);
    runStartedAt = millis();
    runManual = dev.mode == MODE_MANUAL_ON;
    return;
  }
  esp_timer_stop(backupStop);
  saveCounters();
  time_t t = clockNow();
  uint32_t seconds = (millis() - runStartedAt) / 1000;
  hour.litres += dev.runLitres;
  if (t && hour.nRuns < 4) hour.runs[hour.nRuns++] = { (uint32_t)(t - seconds), (uint16_t)seconds, dev.runLitres, runManual };
}

// ---------- Sensors ----------
int readRaw(int pin, int& spread) {
  long sum = 0;
  int low = 4095, high = 0;
  for (int i = 0; i < 10; i++) {
    int v = analogRead(pin);
    sum += v;
    if (v < low) low = v;
    if (v > high) high = v;
    delay(2);
  }
  spread = high - low;
  return sum / 10;
}

void readSensors() {
  int spread, raw = readRaw(SOIL_PIN, spread);
  bool was = dev.fault();
  dev.sample(raw, spread);
  if (dev.fault() != was) sendNow = true;
  rawPh = readRaw(PH_PIN, spread);
  ph = phFrom(rawPh, rawPh7, rawPh4);
  airT = dht.readTemperature();
  hum = dht.readHumidity();
  ds.requestTemperatures();
  soilT = ds.getTempCByIndex(0);
  if (soilT == DEVICE_DISCONNECTED_C) soilT = NAN;
  addToHour();
}

// ---------- Messages ----------
void addNumber(String& s, const char* key, float v, int digits = 1) {
  if (isnan(v)) return;  // no reading = the field is left out
  s += "\""; s += key; s += "\":"; s += String(v, digits); s += ",";
}

String liveJson() {
  String s = "{";
  if (dev.hasSample && !dev.badProbe) addNumber(s, "moisture", dev.moisture);
  addNumber(s, "ph", ph < 0 ? NAN : ph);
  addNumber(s, "soilTemp", soilT);
  addNumber(s, "airTemp", airT);
  addNumber(s, "humidity", hum);
  addNumber(s, "litresToday", dev.litresToday);
  addNumber(s, "runLitres", dev.runLitres);
  addNumber(s, "runFrom", dev.moistureAtStart);
  addNumber(s, "leftSec", dev.leftMs(millis()) / 1000, 0);
  addNumber(s, "pumpRuns", dev.runsToday, 0);
  addNumber(s, "rssi", WiFi.RSSI(), 0);
  char cmd[48];
  snprintf(cmd, sizeof cmd, "\"cmd\":%llu,", (unsigned long long)dev.lastCommand);  // tells the app its command arrived
  s += cmd;
  if (dev.less) { snprintf(cmd, sizeof cmd, "\"lessUntil\":%llu,", (unsigned long long)dev.lessUntil); s += cmd; }
  s += "\"pump\":"; s += dev.pump ? "true" : "false";
  s += ",\"resting\":"; s += dev.resting ? "true" : "false";
  s += ",\"fault\":"; s += dev.fault() ? "true" : "false";
  s += ",\"mode\":\""; s += modeName(dev.mode);
  s += "\",\"target\":["; s += dev.low; s += ","; s += dev.high;
  s += "],\"firmware\":\"" FIRMWARE "\",\"ts\":{\".sv\":\"timestamp\"}}";
  return s;
}

String hourJson(const Hour& h) {
  String s = "{";
  if (h.nMoisture) addNumber(s, "moisture", h.moisture / h.nMoisture);
  if (h.nPh) addNumber(s, "ph", h.ph / h.nPh);
  if (h.nSoilT) addNumber(s, "soilTemp", h.soilT / h.nSoilT);
  if (h.nAirT) addNumber(s, "airTemp", h.airT / h.nAirT);
  if (h.nHum) addNumber(s, "humidity", h.hum / h.nHum);
  addNumber(s, "litres", h.litres);
  s += "\"runs\":[";
  for (int i = 0; i < h.nRuns; i++) {
    const PumpRun& r = h.runs[i];
    if (i) s += ",";
    s += "{\"start\":"; s += r.start; s += "000,\"seconds\":"; s += r.seconds;
    s += ",\"litres\":"; s += String(r.litres, 1); s += ",\"manual\":"; s += r.manual ? "true}" : "false}";
  }
  return s + "]}";
}

// ---------- Cloud ----------
WiFiClientSecure secure;
WiFiClient plain;
String token;
uint32_t tokenAt = 0;

int request(const char* method, const String& url, const String& body, String& answer) {
  HTTPClient http;
  http.setConnectTimeout(4000);
  http.setTimeout(4000);
  bool ok = url.startsWith("https") ? http.begin(secure, url) : http.begin(plain, url);
  if (!ok) return -1;
  http.addHeader("Content-Type", "application/json");
  int code = http.sendRequest(method, body);
  if (code > 0) answer = http.getString();
  else if (url.startsWith("https")) {
    char why[100] = "";
    secure.lastError(why, sizeof why);
    Serial.printf(">> Connection problem: %s %s\n", http.errorToString(code).c_str(), why);
  }
  http.end();
  return code;
}

// The device signs in with its own account. Its token carries the deviceId that the database rules check.
bool signIn() {
  if (strlen(FIREBASE_KEY) == 0) return true;  // local test database
  if (token.length() && millis() - tokenAt < 50UL * 60 * 1000) return true;
  String answer;
  int code = request("POST", "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" FIREBASE_KEY,
                     "{\"email\":\"" DEVICE_EMAIL "\",\"password\":\"" DEVICE_PASSWORD "\",\"returnSecureToken\":true}", answer);
  const char* p = code == 200 ? findValue(answer.c_str(), "idToken") : nullptr;
  if (!p || *p != '"') { Serial.printf(">> Device sign-in failed: HTTP %d\n", code); return false; }
  const char* end = strchr(p + 1, '"');
  if (!end) return false;
  token = "";
  token.concat(p + 1, end - p - 1);
  tokenAt = millis();
  return true;
}

int cloud(const char* method, const String& path, const String& body, String& answer) {
  if (!signIn()) return -1;
  String url = String(FIREBASE_URL) + "/devices/" DEVICE_ID "/" + path + ".json";
  if (token.length()) url += "?auth=" + token;
  int code = request(method, url, body, answer);
  if (code == 401) token = "";  // sign in again next time
  return code;
}

bool cloudReady() { return strlen(FIREBASE_URL) > 0 && !setupMode && WiFi.status() == WL_CONNECTED; }

void sendReadings() {
  String answer;
  int code = cloud("PUT", "live", liveJson(), answer);
  if (code != 200) { Serial.printf(">> Not sent: HTTP %d\n", code); return; }
  if (waitingCount == 0) return;
  // 401 also means "this hour is already saved" (the rules allow each hour once), so do not keep trying.
  code = cloud("PUT", "history/" + String(waiting[0].start) + "000", hourJson(waiting[0]), answer);
  if (code == 200 || code == 401) { for (int i = 1; i < waitingCount; i++) waiting[i - 1] = waiting[i]; waitingCount--; }
}

void applied(Device::Applied result) {
  if (result == Device::SAME || result == Device::WAIT_FOR_CLOCK) return;
  prefs.putULong64("cmd", dev.lastCommand);
  prefs.putInt("low", dev.low);
  prefs.putInt("high", dev.high);
  prefs.putULong64("less", dev.lessUntil);
  sendNow = true;
  Serial.printf(">> App command%s | mode %s | target %d-%d%%\n", result == Device::TOO_OLD ? " skipped, it is too old" : "", modeName(dev.mode), dev.low, dev.high);
}

void readAppCommand() {
  String answer;
  Command c;
  if (cloud("GET", "commands", "", answer) == 200 && parseCommand(answer.c_str(), c)) applied(dev.apply(c, clockMs(), millis()));
}

// ---------- Wi-Fi and setup mode ----------
void joinWifi() {
  WiFi.mode(setupMode ? WIFI_AP_STA : WIFI_STA);
  WiFi.begin(wifiName.c_str(), wifiPass.c_str());
  lastWifiTry = millis();
}

void corsHeaders() {
  web.sendHeader("Access-Control-Allow-Origin", "*");
  web.sendHeader("Access-Control-Allow-Headers", "Content-Type");
}

String quoted(const String& s) {
  String o = "\"";
  for (unsigned i = 0; i < s.length(); i++) {
    char c = s[i];
    if (c == '"' || c == '\\') o += '\\';
    if ((uint8_t)c >= 32) o += c;
  }
  return o + "\"";
}

// The app joins the Wi-Fi "AgriNex-AGX-2041" and sends the farm's Wi-Fi here.
void startSetup() {
  if (setupMode) return;
  setupMode = true;
  WiFi.mode(WIFI_AP_STA);
  WiFi.softAP("AgriNex-" DEVICE_ID, SETUP_PASSWORD);
  Serial.printf(">> Setup mode: join Wi-Fi AgriNex-%s and open http://%s\n", DEVICE_ID, WiFi.softAPIP().toString().c_str());
  web.begin();
}

void setupPages() {
  web.on("/", HTTP_GET, [] {
    web.send(200, "text/html", "<meta name=viewport content='width=device-width'><h2>AgriNex " DEVICE_ID "</h2><form method=post action=/wifi>"
                               "<p>Wi-Fi name<br><input name=ssid required><p>Password<br><input name=pass type=password><p><button>Connect</button></form>");
  });
  web.on("/networks", HTTP_GET, [] {
    int n = WiFi.scanNetworks();
    String s = "[";
    for (int i = 0; i < n && i < 15; i++) {
      if (i) s += ",";
      s += "{\"ssid\":" + quoted(WiFi.SSID(i)) + ",\"rssi\":" + String(WiFi.RSSI(i)) + "}";
    }
    WiFi.scanDelete();
    corsHeaders();
    web.send(200, "application/json", s + "]");
  });
  web.on("/wifi", HTTP_POST, [] {
    corsHeaders();
    String name = web.arg("ssid"), pass = web.arg("pass");
    if (name.length() == 0 || name.length() > 32 || (pass.length() > 0 && pass.length() < 8) || pass.length() > 63) { web.send(400, "application/json", "{\"ok\":false}"); return; }
    wifiName = name;
    wifiPass = pass;
    joinWifi();
    web.send(202, "application/json", "{\"ok\":true}");
  });
  web.on("/status", HTTP_GET, [] {
    corsHeaders();
    web.send(200, "application/json", String("{\"id\":\"" DEVICE_ID "\",\"firmware\":\"" FIRMWARE "\",\"connected\":") + (WiFi.status() == WL_CONNECTED ? "true}" : "false}"));
  });
}

uint32_t joinedInSetupAt = 0;
void lookAfterWifi(uint32_t now) {
  // Hold BOOT for 3 seconds to change the Wi-Fi.
  if (digitalRead(BUTTON_PIN) == HIGH) buttonFrom = 0;
  else if (!buttonFrom) buttonFrom = stamp(now);
  else if (now - buttonFrom > 3000) startSetup();

  bool on = WiFi.status() == WL_CONNECTED;
  if (setupMode) {
    web.handleClient();
    if (!on || wifiName == prefs.getString("wifi", "")) { joinedInSetupAt = 0; return; }
    // Save the Wi-Fi only after it worked, and stay a few seconds so the app can see it.
    if (!joinedInSetupAt) { joinedInSetupAt = stamp(now); return; }
    if (now - joinedInSetupAt < 8000) return;
    prefs.putString("wifi", wifiName);
    prefs.putString("pass", wifiPass);
    web.stop();
    WiFi.softAPdisconnect(true);
    setupMode = false;
    Serial.println(">> Wi-Fi saved, setup finished");
    return;
  }
  if (on) {
    wifiLostAt = 0;
    if (!clockAsked) { configTime(SRI_LANKA, 0, "pool.ntp.org", "time.google.com"); clockAsked = true; Serial.println("Wi-Fi connected"); }
    return;
  }
  if (!wifiLostAt) wifiLostAt = stamp(now);
  if (!prefs.isKey("wifi") && now - wifiLostAt > 20000) { startSetup(); return; }
  if (now - lastWifiTry > 20000) joinWifi();
}

// ---------- Serial commands (testing and calibration) ----------
void readSerial() {
  if (!Serial.available()) return;
  String cmd = Serial.readStringUntil('\n');
  cmd.trim();
  cmd.toUpperCase();
  int a, b;
  if (cmd == "ON") dev.setMode(MODE_MANUAL_ON, DEFAULT_WATER_MINUTES, millis());
  else if (cmd == "OFF") dev.setMode(MODE_MANUAL_OFF, 0, millis());
  else if (cmd == "AUTO") dev.setMode(MODE_AUTO, 0, millis());
  else if (sscanf(cmd.c_str(), "TARGET %d %d", &a, &b) == 2 && dev.setTarget(a, b)) { prefs.putInt("low", a); prefs.putInt("high", b); }
  else if (sscanf(cmd.c_str(), "INTERVAL %d", &a) == 1 && a >= 1 && a <= 3600) { sampleMs = a * 1000UL; prefs.putUInt("every", sampleMs); }
  else if (cmd == "CAL DRY") { dev.rawDry = dev.raw; prefs.putInt("dry", dev.raw); }
  else if (cmd == "CAL WET") { dev.rawWet = dev.raw; prefs.putInt("wet", dev.raw); }
  else if (cmd == "CAL PH7") { rawPh7 = rawPh; prefs.putInt("ph7", rawPh); }
  else if (cmd == "CAL PH4") { rawPh4 = rawPh; prefs.putInt("ph4", rawPh); }
  else if (cmd == "SETUP") startSetup();
  else if (cmd == "JSON") Serial.println(liveJson());
  else { Serial.println("Commands: ON, OFF, AUTO, TARGET 40 60, INTERVAL 300, CAL DRY, CAL WET, CAL PH7, CAL PH4, SETUP, JSON"); return; }
  sendNow = true;
  Serial.printf(">> %s | mode %s | target %d-%d%% | raw moisture %d, raw pH %d | dry %d wet %d | every %lu s\n",
                cmd.c_str(), modeName(dev.mode), dev.low, dev.high, dev.raw, rawPh, dev.rawDry, dev.rawWet, (unsigned long)(sampleMs / 1000));
}

// ---------- Day change ----------
void lookAfterDay() {
  time_t t = clockNow();
  if (!t) return;
  long day = (t + SRI_LANKA) / 86400;
  if (!countersLoaded) {
    countersLoaded = true;
    if (prefs.getLong("day", -1) == day) { dev.litresToday += prefs.getFloat("litres", 0); dev.runsToday += prefs.getInt("runs", 0); }
  } else if (day != today) {
    dev.newDay();
  }
  today = day;
}

void setup() {
  pinMode(RELAY_PIN, OUTPUT);
  digitalWrite(RELAY_PIN, LOW);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  Serial.begin(115200);
  dht.begin();
  ds.begin();

  esp_timer_create_args_t args = {};
  args.callback = onBackupStop;
  args.name = "pump";
  ESP_ERROR_CHECK(esp_timer_create(&args, &backupStop));

  prefs.begin("agrinex", false);
  dev.setTarget(prefs.getInt("low", 40), prefs.getInt("high", 60));
  dev.rawDry = prefs.getInt("dry", 4095);  // a real capacitive sensor is often about 3200 in air
  dev.rawWet = prefs.getInt("wet", 0);     // and about 1300 in water
  dev.lastCommand = prefs.getULong64("cmd", 0);
  dev.lessUntil = prefs.getULong64("less", 0);
  rawPh7 = prefs.getInt("ph7", 2048);
  rawPh4 = prefs.getInt("ph4", 1170);
  sampleMs = prefs.getUInt("every", 2000);
  wifiName = prefs.getString("wifi", FIRST_WIFI);
  wifiPass = prefs.getString("pass", "");

  secure.setCACert(GOOGLE_ROOTS);
  setupPages();
  Serial.printf("AgriNex %s | %s | target %d-%d%% | max run 20 min\n", FIRMWARE, DEVICE_ID, dev.low, dev.high);
  joinWifi();
}

void loop() {
  readSerial();
  uint32_t now = millis();
  // Read more often while the pump runs or a probe has a problem.
  uint32_t every = (dev.pump || dev.fault()) && sampleMs > BUSY_SAMPLE_MS ? BUSY_SAMPLE_MS : sampleMs;
  if (!sampled || now - lastSample >= every) {
    sampled = true;
    lastSample = now;
    readSensors();
    Serial.printf("Moisture %.0f%% | pH %.1f | Soil %.1f C | Air %.1f C | Hum %.0f%% | Pump %s | %.1f L today%s\n",
                  dev.moisture, ph, soilT, airT, hum, dev.pump ? "ON" : "OFF", dev.litresToday,
                  dev.badProbe ? " | FAULT: moisture probe" : dev.noChange ? " | FAULT: moisture did not change" : "");
  }
  lookAfterDay();
  dev.clock(clockMs());
  if (dev.tick(millis())) pumpSwitched();
  lookAfterWifi(now);
  if (!cloudReady()) return;
  if (now - lastPoll >= POLL_MS) { lastPoll = now; readAppCommand(); }
  if (dev.tick(millis())) pumpSwitched();
  if (sendNow || now - lastSend >= SEND_MS) { sendNow = false; lastSend = now; sendReadings(); }
}
