import 'models.dart';

const freeScansPerMonth = 5;

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// 19 Oct
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// 19 Oct 2026
String mediumDate(DateTime d) => '${shortDate(d)} ${d.year}';

/// Mon 19 Oct
String weekDate(DateTime d) => '${_days[d.weekday - 1].substring(0, 3)} ${shortDate(d)}';
String monthName(DateTime d) => _months[d.month - 1];

/// Monday, 19 October
String dayName(DateTime d) => '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// Monday, 19 October 2026
String fullDate(DateTime d) => '${dayName(d)} ${d.year}';
String clockTime(DateTime d) => '${(d.hour + 11) % 12 + 1}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The first day of the next month, when the free scans start again.
DateTime nextMonth(DateTime d) => DateTime(d.year, d.month + 1);

/// 31 January + 1 month = 28 or 29 February.
DateTime addMonths(DateTime d, int n) {
  final last = DateTime(d.year, d.month + n + 1, 0).day;
  return DateTime(d.year, d.month + n, d.day > last ? last : d.day, d.hour, d.minute);
}

/// Maha runs from October to March, so January belongs to the season that started last year.
String seasonKey(String season, DateTime d) => '$season ${season == 'Maha' && d.month < 4 ? d.year - 1 : d.year}';

/// One plan payment (F63, F64).
class Payment {
  const Payment({required this.id, required this.plan, required this.amount, required this.at, this.yearly = false, this.ok = true, this.receipt = '', this.ref = '', this.method = '', this.from, this.to});
  final String id, plan, receipt, ref, method;
  final int amount;
  final DateTime at;
  final bool yearly, ok;

  /// The time this payment covers. [to] is the day of the next payment.
  final DateTime? from, to;
  String get period => from == null || to == null ? '–' : '${shortDate(from!)} – ${mediumDate(to!.subtract(const Duration(days: 1)))}';

  Map<String, Object?> toJson() => {'id': id, 'plan': plan, 'amount': amount, 'at': at.toIso8601String(), 'yearly': yearly, 'ok': ok, 'receipt': receipt, 'ref': ref, 'method': method, 'from': from?.toIso8601String(), 'to': to?.toIso8601String()};
  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
      id: j['id'] as String, plan: j['plan'] as String, amount: j['amount'] as int, at: DateTime.parse(j['at'] as String), yearly: j['yearly'] as bool, ok: j['ok'] as bool,
      receipt: j['receipt'] as String, ref: j['ref'] as String, method: j['method'] as String, from: DateTime.tryParse(j['from'] as String? ?? ''), to: DateTime.tryParse(j['to'] as String? ?? ''));
}

/// The plan as the server knows it.
class PlanInfo {
  const PlanInfo(this.plan, {this.yearly = false, this.renewsAt});
  final String plan;
  final bool yearly;
  final DateTime? renewsAt;
}

/// The kind of a notification. [setting] is its switch in Settings (F66); null cannot be switched off.
enum NoticeType {
  watering('Watering alerts'),
  soil('Soil warnings'),
  offline('Device offline'),
  disease('Disease risk'),
  payment('Payment updates'),
  expert(null),
  report(null),
  booking(null),
  alert(null);

  const NoticeType(this.setting);
  final String? setting;
}

/// One row of F57.
class Notice {
  const Notice(this.id, this.type, this.title, this.detail, this.at, this.screen, {this.read = false, this.critical = false});

  /// The same thing always has the same id, so it is never shown twice.
  final String id, title, detail, screen;
  final NoticeType type;
  final DateTime at;
  final bool read;

  /// "Critical device and pump alerts always stay on."
  final bool critical;
  Notice seen() => Notice(id, type, title, detail, at, screen, read: true, critical: critical);

  Map<String, Object?> toJson() => {'id': id, 'type': type.name, 'title': title, 'detail': detail, 'at': at.toIso8601String(), 'screen': screen, 'read': read, 'critical': critical};
  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
      j['id'] as String, NoticeType.values.byName(j['type'] as String), j['title'] as String, j['detail'] as String, DateTime.parse(j['at'] as String), j['screen'] as String,
      read: j['read'] as bool, critical: j['critical'] as bool);
}

typedef Payer = ({String name, String phone, String city});
Role roleNamed(String? n) => n == 'officer' ? Role.officer : Role.farmer;
