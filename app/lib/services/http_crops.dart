import 'dart:async';
import 'dart:convert';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'services.dart';

/// A message the farmer can read.
class ApiException implements Exception {
  const ApiException(this.message, [this.status = 0]);
  final String message;

  /// HTTP status of the answer. 0 = no answer.
  final int status;
  @override
  String toString() => message;
}

/// Crop advice from the AgriNex backend.
class HttpCrops implements CropService {
  HttpCrops({required this.url, http.Client? client, this.token}) : _http = client ?? http.Client();
  final String url;
  final http.Client _http;

  /// The Firebase sign-in token. Comes with the real sign-in.
  final Future<String?> Function()? token;
  final _details = <String, CropDetail>{};

  static const _images = {'Green gram': Img.greenGram, 'Maize': Img.maize, 'Beans': Img.beans};

  /// Sensors without a reading are left out; the backend never gets a made-up number.
  static Map<String, double> _readings(Reading r) => {
        for (final (k, v) in [('moisture', r.moisture), ('ph', r.ph), ('soilTemp', r.soilTemp), ('airTemp', r.airTemp), ('humidity', r.humidity)])
          if (!v.isNaN) k: v,
      };

  @override
  Future<CropAdvice> recommend({required String season, required String lastCrop, required Reading reading, SoilReport? report}) async {
    final http.Response r;
    try {
      final t = await token?.call();
      r = await _http
          .post(Uri.parse('$url/v1/recommend/crop'),
              headers: {'Content-Type': 'application/json', if (t != null) 'Authorization': 'Bearer $t'},
              body: jsonEncode({
                'fieldId': 'field-1',
                'season': season,
                'lastCrop': lastCrop,
                'readings': _readings(reading),
                if (report != null) 'soilReport': {'N': report.n, 'P': report.p, 'K': report.k, 'pH': report.ph, 'EC': report.ec},
              }))
          .timeout(const Duration(seconds: 20));
    } on Exception {
      throw const ApiException('Could not reach AgriNex. Check your internet and try again.');
    }
    if (r.statusCode != 200) throw ApiException(_error(r));
    try {
      return _advice(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException('Something went wrong. Please try again.');
    }
  }

  static String _error(http.Response r) {
    try {
      // Our own messages are plain text. Technical ones come as a list.
      if (jsonDecode(utf8.decode(r.bodyBytes)) case {'detail': final String s} when r.statusCode < 500) return s;
    } on FormatException {
      // Not from our backend.
    }
    return 'Something went wrong. Please try again.';
  }

  static List<String> _texts(Object? v) => (v as List).cast<String>();
  static (int, int) _pair(Object? v) => switch (v) { [final int a, final int b] => (a, b), _ => throw const FormatException() };

  CropAdvice _advice(Map<String, dynamic> j) {
    final crops = <CropResult>[];
    for (final c in (j['results'] as List).cast<Map<String, dynamic>>()) {
      final name = c['crop'] as String, reasons = _texts(c['reasons']);
      crops.add(CropResult(name, c['score'] as int, _images[name], reasons.take(2).toList()));
      _details[name] = CropDetail(
        days: c['days'] as String? ?? '–',
        water: c['waterNeed'] as String,
        returns: '–', // no price data yet
        helps: reasons,
        watch: _texts(c['watch']),
        fertilizer: [for (final d in (c['schedule'] as List).cast<Map<String, dynamic>>()) (d['when'] as String, d['product'] as String, '${_thousands(d['kgPerAcre'] as num)} kg')],
        tips: c['tips'] as String,
      );
    }
    return CropAdvice(
      source: j['source'] as String,
      crops: crops,
      avoid: _texts(j['avoid']),
      avoidReason: j['avoidReason'] as String,
      plan: [for (final p in (j['plan'] as List).cast<Map<String, dynamic>>()) PlanSeason(p['season'] as String, p['crop'] as String, p['reason'] as String, target: _pair(p['target']))],
    );
  }

  static String _thousands(num v) => v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

  @override
  CropDetail? detail(String crop) => _details[crop];
}
