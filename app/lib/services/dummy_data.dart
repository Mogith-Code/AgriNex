import 'package:agrinex_ui/agrinex_ui.dart';
import 'account.dart';
import 'models.dart';

/// SAMPLE DATA – not real people, payments or readings.
/// Used only while `AppConfig.dummyData` is true. Firestore replaces it later.
class DummyData {
  DummyData._();
  static const plan = [
    PlanSeason('Maha 2026/27', 'Green gram', 'Adds nitrogen after potato', target: (35, 55)),
    PlanSeason('Yala 2027', 'Maize', 'Uses the restored nitrogen', target: (45, 65)),
    PlanSeason('Maha 2027/28', 'Potato', 'Returns after two different families', target: (40, 60)),
  ];

  static const scans = [
    Scan('Potato Late Blight', 'Today · Field 1', 'Watching', Img.late, 'F50'),
    Scan('Early Blight', '20 Oct · Field 1', 'Expert reviewing', Img.early, 'F54'),
    Scan('Healthy leaf', '18 Oct · Field 1', 'Treated', Img.healthy, 'F51'),
    Scan('Healthy leaf', '5 Oct · Field 1', 'Treated', Img.healthy, 'F51'),
    Scan('Leaf spot', '1 Oct · Field 1', 'Watching', Img.spot, 'F52'),
  ];
  /// "Today" in the design.
  static final today = DateTime(2026, 10, 22);
  static Payment _paid(DateTime d, String receipt, {bool ok = true}) => Payment(
      id: receipt, plan: 'Smart Farm', amount: 1500, at: d, ok: ok, receipt: ok ? receipt : '', ref: 'PH-839201847', method: 'Card ending 4821', from: d, to: addMonths(d, 1));
  static List<Payment> get payments => [
        _paid(DateTime(2026, 10, 19), 'AGR-104829'),
        _paid(DateTime(2026, 9, 19), 'AGR-104512'),
        _paid(DateTime(2026, 8, 20), 'AGR-104207'),
        _paid(DateTime(2026, 8, 19), 'failed', ok: false),
        _paid(DateTime(2026, 7, 19), 'AGR-103876'),
      ];
  static List<Notice> get notices => [
        Notice('offline-garden', NoticeType.offline, 'Device offline', 'Home garden', DateTime(2026, 10, 22, 9, 40), 'F28'),
        Notice('humid-2026-10-22', NoticeType.disease, 'High humidity: fungal disease risk', 'Field 1', DateTime(2026, 10, 22, 8, 20), 'F21'),
        Notice('water-sample', NoticeType.watering, 'Watering finished: 35 L used', 'Field 1', DateTime(2026, 10, 22, 6, 10), 'F22'),
        Notice('dry-2026-10-22', NoticeType.soil, 'Soil moisture low in Field 1', 'Field 1', DateTime(2026, 10, 22, 5, 58), 'F27', read: true),
        Notice('scan-sample', NoticeType.expert, 'Answer from an agriculture expert', 'Potato Early Blight', DateTime(2026, 10, 21, 15), 'F54'),
        Notice('report-sample', NoticeType.report, 'Your soil report is ready', 'Renujaan Ravichandran', DateTime(2026, 10, 20), 'F45', read: true),
        Notice('pay-AGR-104829', NoticeType.payment, 'Payment received: LKR 1,500', 'Smart Farm', DateTime(2026, 10, 19), 'F64', read: true),
      ];
  static const officers = [
    Officer('Renujaan Ravichandran', 'Nuwara Eliya', 'Sat 24 Oct', Img.renujaan, '4.8', 86),
    Officer('Kasun Perera', 'Kandapola', 'Mon 26 Oct', Img.kasun, '4.6', 54),
    Officer('Malini Fernando', 'Nanu Oya', 'Wed 28 Oct', Img.malini, '4.9', 112),
  ];
  static final requests = [
    FarmerRequest('Mogith Chandrakumar', 'Nuwara Eliya', '1 acre', DateTime(2026, 10, 24), 'Field 1', '11:00 AM'),
    FarmerRequest('Asvinitha Thevaraja', 'Kandapola', '2 acres', DateTime(2026, 10, 26), 'Vegetable plot', '9:00 AM'),
    FarmerRequest('Rubashalini Rubarajan', 'Nanu Oya', '0.5 acre', DateTime(2026, 10, 28), 'Field 1', '11:00 AM'),
    FarmerRequest('Ruwan Silva', 'Nuwara Eliya', '3 acres', DateTime(2026, 10, 31), 'Vegetable plot', '2:00 PM'),
  ];

  /// The calendar of the design already has the first two.
  static List<FarmerRequest> get visits => [for (final r in requests.take(2)) r.as(VisitStatus.accepted)];
  static final sentReports = [
    SentReport('Ruwan Silva', 'Vegetable plot', DateTime(2026, 10, 21), const SoilReport(n: 22, p: 30, k: 95)),
    SentReport('Mogith Chandrakumar', 'Field 1 · Potato plot', DateTime(2026, 10, 20), const SoilReport()),
    SentReport('Pradeep Senanayake', 'Potato field', DateTime(2026, 10, 17), const SoilReport(n: 15, p: 19, k: 120)),
    SentReport('Kumari Ratnayake', 'Carrot plot', DateTime(2026, 10, 14), const SoilReport(n: 25, p: 28, k: 105)),
  ];
  static const members = [('Sivakumar Rajan', 3), ('Kumari Ratnayake', 2), ('Pradeep Senanayake', 2), ('Nuwan Dissanayake', 2), ('Fathima Rizwan', 2), ('Lakshmi Murugan', 2), ('Chaminda Herath', 2), ('Dilshan Perera', 1), ('Janaki Wijeratne', 1), ('Thushara Bandara', 1)];
}

/// Plans and prices are business rules, not dummy data.
const plans = [
  Plan('Free', 0, 'Registration · 5 Leaf Doctor scans · 1 crop advice per season', 'For trying AgriNex', [('5 Leaf Doctor scans a month', true), ('1 crop advice per season', true), ('Soil reports', false), ('Field device', false), ('Automatic watering', false)]),
  Plan('Soil Report', 150, 'Unlimited advice from reports · Unlimited Leaf Doctor', 'Advice from your soil reports', [('Unlimited Leaf Doctor', true), ('Unlimited crop advice', true), ('Soil reports', true), ('Field device', false), ('Automatic watering', false)]),
  Plan('Smart Farm', 1500, 'Device rental · Live monitoring · Auto watering · Alerts', 'Device for one field and live data', [('Unlimited Leaf Doctor', true), ('Unlimited crop advice', true), ('Soil reports', true), ('Field device (rental)', true), ('Automatic watering and live monitoring', true)]),
  Plan('Farmer Group', 1000, 'For 10 farmers', 'Soil Report plan for up to 10 farmers · LKR 1,000 / month · shared group dashboard', [('Soil Report features for 10 farmers', true), ('Shared group dashboard', true), ('Field device', false), ('Automatic watering', false)]),
];
Plan planNamed(String n) => plans.firstWhere((p) => p.name == n);
