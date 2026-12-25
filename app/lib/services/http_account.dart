import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'account.dart';
import 'http_crops.dart' show ApiException;
import 'models.dart';
import 'services.dart';

typedef Headers = Future<Map<String, String>> Function();

/// One call to the AgriNex backend.
class Api {
  Api(this.url, this.headers, http.Client? client) : _http = client ?? http.Client();
  final String url;
  final Headers headers;
  final http.Client _http;

  Future<Object?> call(String path, [Object? body]) async {
    final http.Response r;
    try {
      final h = await headers(), at = Uri.parse('$url$path');
      r = await (body == null ? _http.get(at, headers: h) : _http.post(at, headers: {...h, 'Content-Type': 'application/json'}, body: jsonEncode(body))).timeout(const Duration(seconds: 20));
    } on Exception {
      throw const ApiException('Could not reach AgriNex. Check your internet and try again.');
    }
    if (r.statusCode == 501) throw const ApiException('This is not connected yet.', 501);
    if (r.statusCode >= 300) throw ApiException(_detail(r) ?? 'Something went wrong. Please try again.', r.statusCode);
    return r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
  }

  /// The server writes a sentence for the person when it says no (4xx).
  static String? _detail(http.Response r) {
    if (r.statusCode >= 500) return null;
    try {
      final d = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['detail'];
      return d is String ? d : null;
    } catch (_) {
      return null;
    }
  }
}

DateTime? _time(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;

/// Payments through the backend. The farmer pays on PayHere's own page, so the app never sees a card number.
class HttpPayments extends PaymentService {
  HttpPayments({required String url, required Headers headers, http.Client? client, Future<bool> Function(Uri)? open, this.pause = const Duration(seconds: 3), this.patience = const Duration(minutes: 15)})
      : _api = Api(url, headers, client),
        _open = open ?? ((u) => launchUrl(u, mode: LaunchMode.externalApplication));
  final Api _api;
  final Future<bool> Function(Uri) _open;
  final Duration pause, patience;
  bool _stop = false;

  @override
  bool get opensPage => true;
  @override
  void stopWaiting() => _stop = true;

  Payment _payment(Map<String, dynamic> j) => Payment(
      id: j['id'] as String, plan: j['plan'] as String, yearly: j['yearly'] as bool, amount: j['amount'] as int, at: _time(j['paidAt'] ?? j['createdAt'])!, ok: j['status'] == 'paid',
      receipt: j['receiptNo'] as String? ?? '', ref: j['payhereRef'] as String? ?? '', method: j['method'] as String? ?? '', from: _time(j['periodStart']), to: _time(j['periodEnd']));

  @override
  Future<PaymentResult> pay({required String item, required int amount, required String method, bool yearly = false, required Payer payer}) async {
    _stop = false;
    final j = await _api('/v1/payments', {'plan': item, 'yearly': yearly, 'name': payer.name, 'phone': payer.phone, 'city': payer.city}) as Map<String, dynamic>;
    final first = j['payment'] as Map<String, dynamic>, id = first['id'] as String;
    if (first['amount'] != amount) throw const ApiException('The price has changed. Please update the app.');
    if (!await _open(Uri.parse(j['checkoutUrl'] as String))) throw const ApiException('The payment page did not open. Please try again.');
    final end = DateTime.now().add(patience);
    while (!_stop && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(pause);
      final Map<String, dynamic> p;
      try {
        p = await _api('/v1/payments/$id') as Map<String, dynamic>;
      } on ApiException {
        continue; // no internet for a moment
      }
      switch (p['status']) {
        case 'paid':
          return PaymentResult(true, payment: _payment(p));
        case 'failed':
          return const PaymentResult(false, reason: 'Payment was declined');
        case 'cancelled':
          return const PaymentResult(false, reason: 'Payment was cancelled');
      }
    }
    // The bank may still answer. The plan then changes at the next refresh.
    return const PaymentResult(false, reason: 'No answer from PayHere yet', unsure: true);
  }

  @override
  Future<PlanInfo?> plan() async {
    final j = await _api('/v1/account') as Map<String, dynamic>;
    return PlanInfo(j['plan'] as String, yearly: j['yearly'] as bool, renewsAt: _time(j['renewsAt']));
  }

  @override
  Future<List<Payment>?> history() async => [for (final p in (await _api('/v1/payments') as List).cast<Map<String, dynamic>>()) _payment(p)];
  @override
  Future<void> cancelPlan() async => _api('/v1/plan/cancel', const <String, Object?>{});
}

class HttpNotices implements NoticeService {
  HttpNotices({required String url, required Headers headers, http.Client? client}) : _api = Api(url, headers, client);
  final Api _api;
  static const _screens = {'payment': 'F64', 'expert': 'F54', 'report': 'F45', 'watering': 'F22', 'soil': 'F21', 'disease': 'F21', 'offline': 'F28', 'booking': 'F43', 'alert': 'F57'};

  @override
  Future<List<Notice>> fetch() async => [
        for (final n in (await _api('/v1/notifications') as List).cast<Map<String, dynamic>>())
          if (_screens[n['type']] case final String to)
            Notice(n['id'] as String, NoticeType.values.byName(n['type'] as String), n['title'] as String, n['detail'] as String, _time(n['at'])!, to, read: n['read'] as bool),
      ];
  @override
  Future<void> markRead(List<String> ids) async => _api('/v1/notifications/read', {'ids': ids});
  Object _phone(String token, Iterable<NoticeType> alerts) => {'token': token, 'alerts': [for (final a in alerts) a.name]};
  @override
  Future<void> register(String token, Iterable<NoticeType> alerts) async => _api('/v1/push-token', _phone(token, alerts));
  @override
  Future<void> forget(String token) async => _api('/v1/push-token/remove', _phone(token, const []));
}
