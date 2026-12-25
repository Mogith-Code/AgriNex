/// The same pump rules as `decidePump()` in the ESP32 sketch.
/// The device makes the real decision; the app uses this only for the dummy device.
enum PumpMode { auto, manualOn, manualOff }

class WateringRules {
  WateringRules({this.min = 40, this.max = 60});
  static const maxRun = Duration(minutes: 20);
  static const rest = Duration(minutes: 10);

  int min, max;
  PumpMode mode = PumpMode.auto;
  bool pumpOn = false;
  int runs = 0;
  Duration manualFor = const Duration(minutes: 10);
  Duration? _startedAt, _restUntil;

  Duration runTime(Duration now) => _startedAt == null ? Duration.zero : now - _startedAt!;
  bool resting(Duration now) => _restUntil != null && now < _restUntil!;

  void _set(bool on, Duration now) {
    if (on == pumpOn) return;
    pumpOn = on;
    _startedAt = on ? now : null;
    if (on) runs++;
  }

  /// [moisture] is null when the probe gives no reading.
  void decide(double? moisture, Duration now) {
    // Safety first: no reading means no watering.
    if (moisture == null) {
      _set(false, now);
      if (mode == PumpMode.manualOn) mode = PumpMode.auto;
      return;
    }
    if (pumpOn && runTime(now) >= maxRun) {
      _set(false, now);
      _restUntil = now + rest;
      if (mode == PumpMode.manualOn) mode = PumpMode.auto;
      return;
    }
    switch (mode) {
      case PumpMode.manualOn:
        if (resting(now)) {
          mode = PumpMode.auto;
        } else if (pumpOn && runTime(now) >= manualFor) {
          _set(false, now);
          mode = PumpMode.auto;
        } else {
          _set(true, now);
        }
      case PumpMode.manualOff:
        _set(false, now);
      case PumpMode.auto:
        if (!pumpOn && moisture < min && !resting(now)) _set(true, now);
        if (pumpOn && moisture >= max) _set(false, now);
    }
  }
}
