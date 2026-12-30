import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'http_crops.dart' show ApiException;
import 'leaf_diseases.dart';
import 'models.dart';
import 'services.dart';

/// Sends leaf photos to the expert team and brings their answers back.
class HttpExpert implements ExpertService {
  HttpExpert({required this.url, http.Client? client, this.headers = _none}) : _http = client ?? http.Client();
  final String url;

  /// The sign-in token, or the development user.
  final Future<Map<String, String>> Function() headers;
  static Future<Map<String, String>> _none() async => const {};
  final http.Client _http;
  static const _wait = Duration(seconds: 25);

  Future<Object?> _call(Future<http.Response> Function() go) async {
    final http.Response r;
    try {
      r = await go().timeout(_wait);
    } on Exception {
      throw const ApiException('Could not reach AgriNex. Check your internet and try again.');
    }
    if (r.statusCode >= 300) throw const ApiException('Something went wrong. Please try again.');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<Object?> _post(String path, Object body) => _call(() async => _http.post(Uri.parse('$url$path'), headers: {...await headers(), 'Content-Type': 'application/json'}, body: jsonEncode(body)));

  @override
  Future<String?> ask(LeafResult? r, Uint8List photo, {required String field, required String farmer, required String district}) async {
    final checked = r != null && r.checked;
    final v = await _post('/v1/scans', {
      'photo': base64Encode(photo),
      'disease': checked ? r.name : '',
      'confidence': checked ? r.confidence : 0,
      if (checked) 'second': r.second,
      if (checked) 'secondConfidence': r.secondConfidence,
      'source': r?.source == 'trained' ? 'trained' : 'demo',
      'fieldName': field, 'farmerName': farmer, 'district': district,
    });
    return (v! as Map)['id'] as String;
  }

  @override
  Future<void> followUp(String id, String question) => _post('/v1/scans/$id/follow-up', {'question': question});

  @override
  Future<List<ExpertCase>> cases() async {
    final v = await _call(() async => _http.get(Uri.parse('$url/v1/scans'), headers: await headers()));
    return [
      for (final s in (v! as List).cast<Map<String, dynamic>>())
        ExpertCase(
          id: s['id'] as String,
          sentAt: DateTime.parse(s['createdAt'] as String).toLocal(),
          result: LeafResult(s['disease'] as String, s['confidence'] as int, second: s['second'] as String, secondConfidence: s['secondConfidence'] as int, source: s['source'] as String, plant: plantOf([s['disease'] as String, s['second'] as String])),
          answer: switch (s['expertAnswer']) {
            {'disease': final String d, 'advice': final String a, 'answeredAt': final String t} => ExpertAnswer(d, a, DateTime.parse(t).toLocal()),
            _ => null,
          },
        ),
    ];
  }

  @override
  Future<Uint8List> photo(String id) async {
    final r = await _http.get(Uri.parse('$url/v1/scans/$id/photo'), headers: await headers()).timeout(_wait);
    if (r.statusCode != 200) throw const ApiException('The photo could not be loaded.');
    return r.bodyBytes;
  }
}
