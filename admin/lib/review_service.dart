import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'admin_service.dart' show Headers, noHeaders;
import 'state.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Leaf photos that wait for an expert, from the backend.
class ReviewService {
  ReviewService({required this.url, this.headers = noHeaders, http.Client? client}) : _http = client ?? http.Client();
  final String url;
  final Headers headers;
  final http.Client _http;
  static const _wait = Duration(seconds: 20);
  final _photos = <String, Uint8List>{};

  Future<List<ReviewScan>> waiting() async {
    final r = await _http.get(Uri.parse('$url/v1/admin/scans'), headers: await headers()).timeout(_wait);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    final out = <ReviewScan>[];
    for (final s in (jsonDecode(utf8.decode(r.bodyBytes)) as List).cast<Map<String, dynamic>>()) {
      final id = s['id'] as String, at = DateTime.parse(s['createdAt'] as String).toLocal(), name = s['disease'] as String;
      String or(String key, String other) => (s[key] as String).isEmpty ? other : s[key] as String;
      out.add(ReviewScan(name.isEmpty ? 'No AI guess' : name, name.isEmpty ? '–' : '${s['confidence']}%', or('district', 'Unknown'), '${at.day} ${_months[at.month - 1]}', at.millisecondsSinceEpoch, '', or('farmerName', 'Unknown farmer'),
          id: id, bytes: _photos[id] ??= await _photo(id), question: s['question'] as String));
    }
    _photos.removeWhere((id, _) => !out.any((s) => s.id == id));
    return out;
  }

  Future<Uint8List> _photo(String id) async {
    final r = await _http.get(Uri.parse('$url/v1/scans/$id/photo'), headers: await headers()).timeout(_wait);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    return r.bodyBytes;
  }

  Future<void> answer(String id, String disease, String advice) async {
    final r = await _http.post(Uri.parse('$url/v1/admin/scans/$id/answer'), headers: {...await headers(), 'Content-Type': 'application/json'}, body: jsonEncode({'disease': disease, 'advice': advice})).timeout(_wait);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
  }
}
