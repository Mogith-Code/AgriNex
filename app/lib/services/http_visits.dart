import 'dart:convert';
import 'dart:typed_data';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:http/http.dart' as http;
import 'account.dart';
import 'http_account.dart';
import 'http_crops.dart' show ApiException;
import 'models.dart';
import 'services.dart';

typedef _Json = Map<String, dynamic>;

/// 2026-10-24
String dayKey(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// The days a farmer can choose. The server checks the same limits.
Iterable<DateTime> visitDays(DateTime today) => [for (var i = 2; i <= 30; i++) DateTime(today.year, today.month, today.day + i)];

String acresText(double a) => '${a == a.roundToDouble() ? a.round() : a} ${a <= 1 ? 'acre' : 'acres'}';

class HttpVisits implements VisitService {
  HttpVisits({required String url, required Headers headers, http.Client? client, DateTime Function()? clock}) : _api = Api(url, headers, client), _now = clock ?? DateTime.now;
  final Api _api;
  final DateTime Function() _now;

  static const _photos = {'renujaan': Img.renujaan, 'kasun': Img.kasun, 'malini': Img.malini};

  Future<List<X>> _list<X>(String path, X Function(_Json) read) async => [for (final j in (await _api(path) as List).cast<_Json>()) read(j)];
  Future<_Json> _post(String path, [Object body = const <String, Object?>{}]) async => await _api(path, body) as _Json;

  @override
  Future<void> saveProfile({required String name, required String phone, required String district, required double acres, required String lastCrop}) =>
      _api('/v1/profile', {'name': name, 'phone': phone, 'district': district, 'landAcres': acres, 'lastCrop': lastCrop});
  @override
  Future<SavedProfile?> profile() async {
    try {
      final j = await _api('/v1/profile') as _Json;
      return (
        name: j['name'] as String, phone: j['phone'] as String, district: j['district'] as String, acres: (j['landAcres'] as num).toDouble(),
        lastCrop: j['lastCrop'] as String, deviceId: j['deviceId'] as String?, fieldName: j['fieldName'] as String, //
      );
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<void> linkDevice(String deviceId, String field) => _api('/v1/device', {'deviceId': deviceId, 'fieldName': field});

  Officer _officer(_Json j) {
    final taken = {...(j['taken'] as List).cast<String>()}, rating = (j['rating'] as num?)?.toDouble();
    final next = visitDays(_now()).where((d) => visitTimes.any((t) => !taken.contains('${dayKey(d)} $t'))).firstOrNull;
    return Officer(j['name'] as String, j['areas'] as String, next == null ? 'Fully booked' : weekDate(next), _photos[j['photo']], rating == null ? 'New' : '$rating', j['reviews'] as int,
        fee: j['visitFee'] as int, uid: j['uid'] as String, taken: taken);
  }

  @override
  Future<List<Officer>> officers() => _list('/v1/officers', _officer);

  FarmerRequest _visit(_Json j) => FarmerRequest(j['farmerName'] as String, j['district'] as String, acresText((j['fieldAcres'] as num).toDouble()), DateTime.parse(j['day'] as String), j['fieldName'] as String, j['time'] as String,
      id: j['id'] as String, status: VisitStatus.values.byName(j['status'] as String), lastCrop: j['lastCrop'] as String, phone: j['farmerPhone'] as String, fee: j['visitFee'] as int, notes: j['notes'] as String, officer: j['officerName'] as String);

  @override
  Future<FarmerRequest> book(Booking b) async => _visit(await _post('/v1/bookings', {'officerUid': b.officer.uid, 'day': dayKey(b.day), 'time': b.time, 'fieldName': b.field, 'fieldAcres': b.acres, 'notes': b.notes}));
  @override
  Future<List<FarmerRequest>> myVisits() => _list('/v1/bookings', _visit);
  @override
  Future<FarmerRequest> cancel(String id) async => _visit(await _post('/v1/bookings/$id/cancel'));

  SentReport _report(_Json j) {
    double n(String k) => (j[k] as num).toDouble();
    return SentReport(j['farmerName'] as String, j['fieldName'] as String, DateTime.parse(j['sentAt'] as String).toLocal(),
        SoilReport(n: n('N'), p: n('P'), k: n('K'), ph: n('pH'), ec: n('EC'), date: j['testDate'] as String, lab: j['lab'] as String),
        notes: j['notes'] as String, officer: j['officerName'] as String, id: j['id'] as String);
  }

  @override
  Future<List<SentReport>> myReports() => _list('/v1/reports', _report);

  OfficerAccount _me(_Json j) => OfficerAccount(
      name: j['name'] as String, phone: j['phone'] as String, district: j['district'] as String, areas: j['areas'] as String, qualification: j['qualification'] as String, fee: j['visitFee'] as int, status: j['status'] as String,
      reason: j['reason'] as String, rating: (j['rating'] as num?)?.toDouble(), reviews: j['reviews'] as int, visits: j['visits'] as int, since: DateTime.parse(j['appliedAt'] as String).toLocal());

  @override
  Future<OfficerAccount?> me() async {
    try {
      return _me(await _api('/v1/officer/me') as _Json);
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<OfficerAccount> apply(OfficerAccount a, Uint8List certificate) async => _me(await _post('/v1/officer/apply',
      {'name': a.name, 'phone': a.phone, 'district': a.district, 'areas': a.areas, 'qualification': a.qualification, 'visitFee': a.fee, 'certificate': base64Encode(certificate)}));
  @override
  Future<OfficerAccount> edit(String areas, int fee) async => _me(await _post('/v1/officer/profile', {'areas': areas, 'visitFee': fee}));
  @override
  Future<List<FarmerRequest>> requests() => _list('/v1/officer/bookings', _visit);
  @override
  Future<FarmerRequest> answer(String id, {required bool accept}) async => _visit(await _post('/v1/officer/bookings/$id/${accept ? 'accept' : 'decline'}'));
  @override
  Future<SentReport> sendReport(String id, SoilReport r, String notes) async =>
      _report(await _post('/v1/officer/bookings/$id/report', {'N': r.n, 'P': r.p, 'K': r.k, 'pH': r.ph, 'EC': r.ec, 'testDate': r.date, 'lab': r.lab, 'notes': notes}));
  @override
  Future<List<SentReport>> sentReports() => _list('/v1/officer/reports', _report);
}
