// Small wrapper that opens rules.h to JavaScript (tests and simulator).
#include "../agrinex-device/rules.h"
using namespace agrinex;
#define API extern "C" __attribute__((visibility("default")))
extern "C" void* memset(void* d, int v, __SIZE_TYPE__ n) { char* p = (char*)d; while (n--) *p++ = (char)v; return d; }
extern "C" void* memcpy(void* d, const void* s, __SIZE_TYPE__ n) { char* p = (char*)d; const char* q = (const char*)s; while (n--) *p++ = *q++; return d; }
static Device d;
static char text[1024];
API char* buffer() { return text; }
API void reset() { d = Device(); }
API void calibrate(int dry, int wet) { d.rawDry = dry; d.rawWet = wet; }
API void sample(int raw, int spread) { d.sample(raw, spread); }
API int tick(uint32_t now) { return d.tick(now); }
API int command(double epochMs, uint32_t now) { Command c; if (!parseCommand(text, c)) return -1; return d.apply(c, (uint64_t)epochMs, now); }
API void newDay() { d.newDay(); }
API double lastCommand() { return (double)d.lastCommand; }
API int pump() { return d.pump; }
API int mode() { return d.mode; }
API int fault() { return d.fault(); }
API int hasMoisture() { return d.hasSample && !d.badProbe; }
API int resting() { return d.resting; }
API int runs() { return d.runsToday; }
API void clock(double epochMs) { d.clock((uint64_t)epochMs); }
API double lessUntil() { return d.less ? (double)d.lessUntil : 0; }
API int lowNow() { return d.lowNow(); }
API int highNow() { return d.highNow(); }
API int low() { return d.low; }
API int high() { return d.high; }
API double moisture() { return d.moisture; }
API double startMoisture() { return d.moistureAtStart; }
API double litres() { return d.litresToday; }
API double runLitres() { return d.runLitres; }
API double left(uint32_t now) { return d.leftMs(now); }
API double ph(int raw, int p7, int p4) { return phFrom(raw, p7, p4); }
API const char* why() { return d.why; }
