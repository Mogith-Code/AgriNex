/// The same pump rules as `firmware/agrinex-device/rules.h`.
/// The device makes the real decision; the app uses this only for the dummy device.
/// `test/firmware_trace.dart` checks that both give the same answers.
enum PumpMode {
  auto('auto'),
  manualOn('manual_on'),
  manualOff('manual_off');

  const PumpMode(this.wire);

  /// The name used in messages between the app and the device.
  final String wire;
}

class WateringRules {
  WateringRules({this.min = 40, this.max = 60});
  static const maxRun = Duration(minutes: 20);
  static const rest = Duration(minutes: 10);

  int min, max;

  /// "Less water": the target is 10 points lower.
  bool less = false;
  int get _lower => !less ? 0 : (min - 5).clamp(0, 10);
  PumpMode mode = PumpMode.auto;
  bool pumpOn = false;
  int runs = 0;
  Duration _manualFor = const Duration(minutes: 10), _manualFrom = Duration.zero, _startedAt = Duration.zero;
  Duration? _restFrom;

  bool resting(Duration now) => _restFrom != null && now - _restFrom! < rest;

  void setMode(PumpMode m, Duration now, {int minutes = 10}) {
    mode = m;
    _manualFrom = now;
    _manualFor = Duration(minutes: minutes < 1 || minutes > 20 ? 10 : minutes);
  }

  /// Time left before the pump stops by itself.
  Duration left(Duration now) {
    if (!pumpOn) return Duration.zero;
    var d = maxRun - (now - _startedAt);
    if (mode == PumpMode.manualOn) {
      final manual = _manualFor - (now - _manualFrom);
      if (manual < d) d = manual;
    }
    return d.isNegative ? Duration.zero : d;
  }

  void _set(bool on, Duration now) {
    if (on == pumpOn) return;
    pumpOn = on;
    if (!on) return;
    _startedAt = now;
    runs++;
  }

  /// [moisture] is null when the probe gives no reading.
  void decide(double? moisture, Duration now) {
    // Safety first: no reading means no watering.
    if (moisture == null) {
      _set(false, now);
      if (mode == PumpMode.manualOn) mode = PumpMode.auto;
      return;
    }
    if (pumpOn && now - _startedAt >= maxRun) {
      _set(false, now);
      _restFrom = now;
      if (mode == PumpMode.manualOn) mode = PumpMode.auto;
      return;
    }
    switch (mode) {
      case PumpMode.manualOn:
        if (resting(now)) {
          mode = PumpMode.auto;
        } else if (now - _manualFrom >= _manualFor) {
          _set(false, now);
          mode = PumpMode.auto;
        } else {
          _set(true, now);
        }
      case PumpMode.manualOff:
        _set(false, now);
      case PumpMode.auto:
        if (!pumpOn && moisture < min - _lower && !resting(now)) _set(true, now);
        if (pumpOn && moisture >= max - _lower) _set(false, now);
    }
  }
}
