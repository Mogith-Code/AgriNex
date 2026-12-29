import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'services.dart';

/// The real field device, through the Realtime Database web API.
/// The local simulator (`tool/device_sim`) answers the same addresses.
class RealtimeDevice extends DeviceService {
  RealtimeDevice({required String url, required this.id, http.Client? client, this.token, DateTime Function()? clock})
      : _base = '${url.replaceAll(RegExp(r'/+$'), '')}/devices/$id',
        _http = client ?? http.Client(),
        _now = clock ?? DateTime.now;

  String id;
  final String _base;
  final http.Client _http;
  final DateTime Function() _now;

  /// Gives the Firebase sign-in token. Added in the accounts phase.
  final Future<String?> Function()? token;

  static const _timeout = Duration(seconds: 8);
  static const _offlineAfter = Duration(seconds: 45);
  static const _answerWithin = Duration(seconds: 15);
  static const _none = Reading(moisture: double.nan, ph: double.nan, soilTemp: double.nan, airTemp: double.nan, humidity: double.nan);

  Reading _live = _none;
  bool _loading = true, _resting = false, _asking = false;
  int _ts = 0, _handled = 0, _ticks = 0, _leftSec = 0;
  int? _rssi;
  double _runLitres = 0, _runFrom = double.nan;
  String _firmware = '–';

  /// Phone time when a new message was noticed, so a wrong phone clock does not matter for long.
  DateTime? _seenAt;
  Timer? _timer;

  // Shown at once, until the device answers.
  String? _wantMode;
  (int, int)? _wantTarget;
  int _wantMinutes = 10, _sendNo = 0;

  bool _failed = false;

  @override
  void use(String deviceId) {
    if (deviceId == id) return;
    id = deviceId;
    _live = _none;
    _loading = true;
    _failed = false;
    _ts = _handled = _leftSec = 0;
    _seenAt = null;
    _rssi = null;
    _firmware = '–';
    _less = false;
    refresh();
  }

  @override
  Reading get reading => _wantMode == null && _wantTarget == null ? _live : _live.copyWith(mode: _wantMode, target: _wantTarget);
  @override
  bool get loading => _loading;
  @override
  bool get online => _seenAt != null && _now().difference(_seenAt!) < _offlineAfter;
  @override
  bool get noInternet => _failed && _ts == 0;
  @override
  DateTime? get lastSeen => _ts == 0 ? null : DateTime.fromMillisecondsSinceEpoch(_ts);
  @override
  int? get rssi => _rssi;
  @override
  String get firmware => _firmware;
  @override
  bool get resting => _resting;
  @override
  double get litresThisRun => _runLitres;
  @override
  double get startMoisture => _runFrom;
  @override
  Duration get left {
    if (!_live.pump || _seenAt == null) return Duration.zero;
    final d = Duration(seconds: _leftSec) - _now().difference(_seenAt!);
    return d.isNegative ? Duration.zero : d;
  }

  // Ask only while a screen is listening.
  @override
  void addListener(void Function() listener) {
    super.addListener(listener);
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (_loading) unawaited(refresh());
  }

  @override
  void removeListener(void Function() listener) {
    super.removeListener(listener);
    if (!hasListeners) _stopTimer();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    if (++_ticks % 3 == 0) {
      unawaited(refresh());
    } else if (_live.pump) {
      notifyListeners(); // the countdown
    }
  }

  Future<Uri> _uri(String path, [Map<String, String> query = const {}]) async {
    final t = await token?.call();
    return Uri.parse('$_base/$path.json').replace(queryParameters: {...query, 'auth': ?t}.isEmpty ? null : {...query, 'auth': ?t});
  }

  Future<Object?> _get(String path, [Map<String, String> query = const {}]) async {
    final r = await _http.get(await _uri(path, query)).timeout(_timeout);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  @override
  Future<void> refresh() async {
    if (_asking) return;
    _asking = true;
    try {
      final v = await _get('live');
      if (v is Map) _read(v);
      _loading = _failed = false;
    } catch (_) {
      // No internet: keep the last values. `online` turns false by itself.
      _loading = false;
      _failed = true;
    } finally {
      _asking = false;
    }
    if (!_disposed) notifyListeners();
  }

  static double _n(Object? v) => v is num ? v.toDouble() : double.nan;
  static int _i(Object? v) => v is num ? v.toInt() : 0;

  void _read(Map<Object?, Object?> v) {
    final ts = _i(v['ts']);
    if (ts != 0 && ts == _ts) return;
    final first = _ts == 0;
    _ts = ts;
    // The first message can be old; later ones are new because they changed.
    _seenAt = first ? DateTime.fromMillisecondsSinceEpoch(ts) : _now();
    if (_seenAt!.isAfter(_now())) _seenAt = _now();
    final t = v['target'];
    _live = Reading(
      moisture: _n(v['moisture']), ph: _n(v['ph']), soilTemp: _n(v['soilTemp']), airTemp: _n(v['airTemp']), humidity: _n(v['humidity']),
      pump: v['pump'] == true, mode: v['mode'] is String ? v['mode']! as String : 'auto',
      litresToday: v['litresToday'] is num ? _n(v['litresToday']) : 0, pumpRuns: _i(v['pumpRuns']), fault: v['fault'] == true,
      target: t is List && t.length == 2 && t.every((x) => x is num) ? (_i(t[0]), _i(t[1])) : _live.target,
    );
    _leftSec = _i(v['leftSec']);
    _runLitres = v['runLitres'] is num ? _n(v['runLitres']) : 0;
    _runFrom = _n(v['runFrom']);
    _resting = v['resting'] == true;
    _rssi = v['rssi'] is num ? _i(v['rssi']) : null;
    _firmware = v['firmware'] is String ? 'v${v['firmware']}' : '–';
    _handled = _i(v['cmd']);
    _less = _i(v['lessUntil']) > 0;
  }

  /// Writes the whole command each time. A command that is still waiting is
  /// sent again with the new one, so the last write never loses it.
  Future<CommandResult> _send({String? mode, int minutes = 10, (int, int)? target, bool? less}) async {
    final no = ++_sendNo;
    if (mode != null) {
      _wantMode = mode;
      _wantMinutes = minutes;
    }
    if (target != null) _wantTarget = target;
    if (less != null) _wantLess = less;
    notifyListeners();
    try {
      final body = jsonEncode({
        'mode': ?_wantMode,
        if (_wantMode == 'manual_on') 'waterMinutes': _wantMinutes,
        if (_wantTarget case (final a, final b)) 'target': [a, b],
        if (_wantLess != null) 'lessHours': _wantLess! ? 48 : 0,
        'ts': {'.sv': 'timestamp'},
      });
      final r = await _http.put(await _uri('commands'), body: body).timeout(_timeout);
      if (r.statusCode != 200) return CommandResult.noAnswer;
      final sent = _i((jsonDecode(r.body) as Map)['ts']);
      final end = _now().add(_answerWithin);
      while (!_disposed && _now().isBefore(end)) {
        await refresh();
        if (_handled >= sent) return CommandResult.done;
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
      return CommandResult.noAnswer;
    } catch (_) {
      return CommandResult.noAnswer;
    } finally {
      // Show what the device really does again, unless a newer command is on its way.
      if (no == _sendNo) {
        _wantMode = null;
        _wantTarget = null;
        _wantLess = null;
        if (!_disposed) notifyListeners();
      }
    }
  }

  @override
  Future<CommandResult> waterNow({int minutes = 10}) async {
    final r = await _send(mode: 'manual_on', minutes: minutes);
    return r == CommandResult.done && !_live.pump ? CommandResult.refused : r;
  }

  @override
  Future<CommandResult> stop() => _send(mode: 'manual_off');
  @override
  Future<CommandResult> setAuto(bool on) => _send(mode: on ? 'auto' : 'manual_off');
  @override
  Future<CommandResult> setTarget(int min, int max) => _send(target: (min, max));

  bool _less = false;
  bool? _wantLess;
  @override
  bool get lessWater => _wantLess ?? _less;
  @override
  Future<CommandResult> setLessWater(bool on) => _send(less: on);

  @override
  Future<List<HourSummary>> history(int days) async {
    final from = _now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final v = await _get('history', {'orderBy': r'"$key"', 'startAt': '"$from"'});
    if (v is! Map) return const [];
    final out = <HourSummary>[];
    for (final MapEntry(:key, :value) in v.entries) {
      final t = int.tryParse('$key');
      if (t == null || value is! Map) continue;
      final runs = value['runs'];
      out.add(HourSummary(
        DateTime.fromMillisecondsSinceEpoch(t),
        moisture: _n(value['moisture']), ph: _n(value['ph']), soilTemp: _n(value['soilTemp']), airTemp: _n(value['airTemp']), humidity: _n(value['humidity']),
        litres: value['litres'] is num ? _n(value['litres']) : 0,
        runs: [
          if (runs is List)
            for (final r in runs)
              if (r is Map) PumpRun(DateTime.fromMillisecondsSinceEpoch(_i(r['start'])), Duration(seconds: _i(r['seconds'])), r['litres'] is num ? _n(r['litres']) : 0, manual: r['manual'] == true),
        ],
      ));
    }
    return out..sort((a, b) => a.time.compareTo(b.time));
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    _stopTimer();
    _http.close();
    super.dispose();
  }
}

/// Talks to a new device on its own setup Wi-Fi.
class HttpDeviceSetup implements DeviceSetup {
  HttpDeviceSetup(this.url, {http.Client? client, this.tries = 20, this.pause = const Duration(seconds: 1)}) : _http = client ?? http.Client();
  final String url;
  final int tries;
  final Duration pause;
  final http.Client _http;

  @override
  Future<List<(String, int)>> networks() async {
    final r = await _http.get(Uri.parse('$url/networks')).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    final best = <String, int>{};
    for (final n in jsonDecode(utf8.decode(r.bodyBytes)) as List) {
      final name = '${n['ssid']}', signal = (n['rssi'] as num).toInt();
      if (name.isNotEmpty && signal > (best[name] ?? -999)) best[name] = signal;
    }
    return [for (final e in best.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  @override
  Future<bool> connect(String ssid, String password) async {
    final r = await _http.post(Uri.parse('$url/wifi'), body: {'ssid': ssid, 'pass': password}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 202) return false;
    for (var i = 0; i < tries; i++) {
      await Future<void>.delayed(pause);
      try {
        final s = await _http.get(Uri.parse('$url/status')).timeout(const Duration(seconds: 4));
        if ((jsonDecode(s.body) as Map)['connected'] == true) return true;
      } catch (_) {
        // The phone can lose the setup Wi-Fi for a moment.
      }
    }
    return false;
  }
}
