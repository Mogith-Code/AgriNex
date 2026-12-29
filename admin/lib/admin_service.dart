import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'state.dart';

typedef _Json = Map<String, dynamic>;

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String dateText(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String timeText(DateTime d) => '${d.day} ${_months[d.month - 1]} · ${(d.hour + 11) % 12 + 1}:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String agoText(Duration d) => d.inMinutes < 1 ? 'Just now' : d.inMinutes < 60 ? '${d.inMinutes} min ago' : d.inHours < 24 ? '${d.inHours} hrs ago' : '${d.inDays} ${d.inDays == 1 ? 'day' : 'days'} ago';

/// 1500 -> LKR 1,500
String lkr(num n) => 'LKR ${thousands(n)}';
String thousands(num n) => n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

/// The server said no, with a sentence for the person.
class AdminException implements Exception {
  const AdminException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The newest reading of one device. A missing sensor value is null.
class LiveReading {
  const LiveReading({required this.at, this.moisture, this.ph, this.soilTemp, this.airTemp, this.humidity, this.pump = false, this.fault = false, this.runs = 0, this.litres = 0, this.firmware = '–', this.rssi});
  final DateTime at;
  final double? moisture, ph, soilTemp, airTemp, humidity;
  final bool pump, fault;
  final int runs;
  final double litres;
  final String firmware;
  final int? rssi;
  bool get online => DateTime.now().difference(at) < const Duration(minutes: 1);
}

/// Everything the admin panel shows, read in one go.
class AdminData {
  const AdminData(this.farmers, this.officers, this.payments, this.rules, this.alerts, this.audit, this.readings);
  final List<Farmer> farmers;
  final List<Application> officers;
  final List<PaymentRow> payments;
  final List<CropRule> rules;
  final List<Alert> alerts;
  final List<Audit> audit;

  /// By device number. Null when no device database is set.
  final Map<String, LiveReading>? readings;
}

typedef Headers = Future<Map<String, String>> Function();
Future<Map<String, String>> noHeaders() async => const {};

/// The admin part of the AgriNex backend.
class AdminService {
  AdminService({required this.url, this.devicesUrl = '', this.headers = noHeaders, http.Client? client}) : _http = client ?? http.Client();
  final String url, devicesUrl;
  final Headers headers;
  final http.Client _http;

  Future<http.Response> _call(String path, [Object? body]) async {
    final http.Response r;
    try {
      final at = Uri.parse('$url/v1/admin/$path'), headers = await this.headers();
      r = await (body == null ? _http.get(at, headers: headers) : _http.post(at, headers: {...headers, 'Content-Type': 'application/json'}, body: jsonEncode(body))).timeout(const Duration(seconds: 20));
    } on Exception {
      throw const AdminException('Could not reach the AgriNex server.');
    }
    if (r.statusCode < 300) return r;
    Object? why;
    try {
      why = r.statusCode < 500 ? (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['detail'] : null;
    } catch (_) {
      // Not our JSON.
    }
    throw AdminException(why is String ? why : r.statusCode == 501 ? 'This is not connected yet.' : 'Something went wrong. Please try again.');
  }

  static List<_Json> _list(http.Response r) => (jsonDecode(utf8.decode(r.bodyBytes)) as List).cast<_Json>();
  static DateTime _time(Object? v) => DateTime.parse(v! as String).toLocal();

  Future<LiveReading?> _reading(String id) async {
    try {
      final r = await _http.get(Uri.parse('$devicesUrl/devices/$id/live.json')).timeout(const Duration(seconds: 10));
      final v = jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode != 200 || v is! Map || v['ts'] is! num) return null;
      double? n(String k) => v[k] is num ? (v[k] as num).toDouble() : null;
      return LiveReading(
          at: DateTime.fromMillisecondsSinceEpoch((v['ts'] as num).toInt()), moisture: n('moisture'), ph: n('ph'), soilTemp: n('soilTemp'), airTemp: n('airTemp'), humidity: n('humidity'), pump: v['pump'] == true, fault: v['fault'] == true,
          runs: n('pumpRuns')?.toInt() ?? 0, litres: n('litresToday') ?? 0, firmware: v['firmware'] is String ? 'v${v['firmware']}' : '–', rssi: n('rssi')?.toInt());
    } catch (_) {
      return null;
    }
  }

  Future<AdminData> load() async {
    final [f, o, p, c, b, a] = await Future.wait([for (final x in ['farmers', 'officers', 'payments', 'crop-rules', 'alerts', 'audit']) _call(x)]);
    final farmers = _list(f), ids = [for (final j in farmers) ?j['deviceId'] as String?];
    final found = devicesUrl.isEmpty ? null : await Future.wait(ids.map(_reading));
    final readings = found == null ? null : {for (final (i, r) in found.indexed) ids[i]: ?r};
    String device(String? id) => id == null ? 'No device' : readings == null ? 'Not known' : (readings[id]?.online ?? false) ? 'Online' : 'Offline';
    return AdminData(
      [
        for (final j in farmers)
          Farmer(j['name'] as String, phoneText(j['phone'] as String), j['district'] as String, j['plan'] as String, device(j['deviceId'] as String?), dateText(_time(j['joinedAt'])), j['suspended'] == true ? 'Suspended' : 'Active',
              uid: j['uid'] as String, acres: (j['landAcres'] as num).toDouble(), lastCrop: j['lastCrop'] as String, deviceId: j['deviceId'] as String?, field: j['fieldName'] as String, renews: j['renewsAt'] == null ? null : dateText(_time(j['renewsAt'])), sample: j['sample'] == true),
      ],
      [
        for (final j in _list(o))
          Application(j['name'] as String, j['district'] as String, j['qualification'] as String, dateText(_time(j['appliedAt'])), phoneText(j['phone'] as String), j['areas'] as String,
              uid: j['uid'] as String, fee: j['visitFee'] as int, hasCertificate: j['hasCertificate'] == true, rating: (j['rating'] as num?)?.toDouble(), reviews: j['reviews'] as int, visits: j['visits'] as int, earnings: j['earnings'] as int, sample: j['sample'] == true)
            ..status = const {'pending': 'Pending approval', 'active': 'Active', 'rejected': 'Rejected'}[j['status']]!
            ..reason = j['reason'] as String,
      ],
      [
        for (final j in _list(p))
          PaymentRow(_time(j['at']), j['farmer'] as String, j['plan'] as String, j['amount'] as int, j['payhereRef'] as String? ?? '–', const {'paid': 'Paid', 'failed': 'Failed', 'refunded': 'Refunded'}[j['status']] ?? '${j['status']}', uid: j['uid'] as String),
      ],
      [for (final j in _list(c)) _rule(j)],
      [
        for (final j in _list(b))
          Alert(timeText(_time(j['sentAt'])), j['title'] as String, j['type'] as String, j['target'] == 'all' ? 'All farmers' : j['value'] as String, thousands(j['reached'] as int), j['reached'] == 0 ? '–' : '${((j['opened'] as int) * 100 / (j['reached'] as int)).round()}%', 'Sent'),
      ],
      [for (final j in _list(a)) Audit(timeText(_time(j['at'])), j['admin'] as String, j['action'] as String, j['area'] as String, j['details'] as String, j['ip'] as String)],
      readings,
    );
  }

  static CropRule _rule(_Json j) {
    double n(String k, int i) => ((j[k] as List)[i] as num).toDouble();
    return CropRule(j['crop'] as String, j['family'] as String, n('moisture', 0), n('moisture', 1), n('ph', 0), n('ph', 1), (j['avoidAfter'] as List).join(', '), j['note'] as String, fertilizer: j['fertilizerText'] as String, treatment: j['treatmentText'] as String);
  }

  Future<void> setSuspended(String uid, bool on) => _call('farmers/$uid/${on ? 'suspend' : 'activate'}', const <String, Object?>{});
  Future<void> decide(String uid, {required bool approve, String reason = ''}) => _call('officers/$uid/${approve ? 'approve' : 'reject'}', approve ? const <String, Object?>{} : {'reason': reason});
  Future<Uint8List> certificate(String uid) async => (await _call('officers/$uid/certificate')).bodyBytes;
  Future<void> saveRule(CropRule r) => _call('crop-rules', {
        'crop': r.crop, 'family': r.family, 'moisture': [r.mMin, r.mMax], 'ph': [r.phMin, r.phMax], 'avoidAfter': [for (final c in r.avoid.split(',')) if (c.trim().isNotEmpty) c.trim()],
        'note': r.longNote.isEmpty ? r.note : r.longNote, 'fertilizerText': r.fertilizer, 'treatmentText': r.treatment,
      });

  /// Returns how many farmers got it.
  Future<int> broadcast({required String title, required String message, required String type, required String target, String value = ''}) async =>
      (jsonDecode(utf8.decode((await _call('broadcast', {'title': title, 'message': message, 'type': type, 'target': target, 'value': value})).bodyBytes)) as Map)['reached'] as int;
}

/// 0771234567 -> +94 77 123 4567
String phoneText(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  if (d.length < 9) return p.isEmpty ? '–' : p;
  final n = d.substring(d.length - 9);
  return '+94 ${n.substring(0, 2)} ${n.substring(2, 5)} ${n.substring(5)}';
}
