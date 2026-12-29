import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'admin_auth.dart';
import 'admin_service.dart';
import 'review_service.dart';

/* SAMPLE DATA – not real people, payments or readings.
   Used only while `AppConfig.dummyData` is true. Firestore replaces it later. */

class Farmer {
  Farmer(this.name, this.phone, this.district, this.plan, this.device, this.joined, this.account, {this.uid = '', this.acres = 1, this.lastCrop = '', this.deviceId, this.field = 'Field 1', this.renews, this.sample = false});

  /// Empty for the sample farmers of the design. [sample] marks sample accounts on the server.
  final String uid, lastCrop, field;
  final String? deviceId, renews;
  final double acres;
  final bool sample;
  final String name, phone, district, plan, device, joined;
  String account;
}

class FieldDevice {
  const FieldDevice(this.id, this.farmer, this.field, this.district, this.status, this.last, this.moisture, this.runs, this.firmware);
  final String id, farmer, field, district, status, last, moisture, runs, firmware;
}

class Application {
  Application(this.name, this.district, this.qualification, this.date, this.phone, this.areas, {this.uid = '', this.fee = 1500, this.hasCertificate = false, this.rating, this.reviews = 0, this.visits = 0, this.earnings = 0, this.sample = false});
  final String uid;
  final int fee, reviews, visits, earnings;
  final double? rating;
  final bool hasCertificate, sample;
  final String name, district, qualification, date, phone, areas;
  String status = 'Pending approval', reason = '';
}

class ActiveOfficer {
  const ActiveOfficer(this.name, this.areas, this.rating, this.visits, this.earnings, {this.sample = false});
  final String name, areas, rating, visits, earnings;
  final bool sample;
}

class ReviewScan {
  const ReviewScan(this.disease, this.confidence, this.district, this.date, this.order, this.image, this.farmer, {this.id, this.bytes, this.question = ''});
  final String disease, confidence, district, date, image, farmer, question;

  /// Set for photos from the backend. Sample scans have none.
  final String? id;
  final Uint8List? bytes;
  final int order;
}

class CropRule {
  CropRule(this.crop, this.family, this.mMin, this.mMax, this.phMin, this.phMax, this.avoid, this.note, {this.longNote = '', this.fertilizer = '', this.treatment = ''});
  String crop, family, avoid, note, longNote, fertilizer, treatment;
  double mMin, mMax, phMin, phMax;

  /// Takes over all values of [r].
  CropRule like(CropRule r) => this
    ..crop = r.crop
    ..family = r.family
    ..mMin = r.mMin
    ..mMax = r.mMax
    ..phMin = r.phMin
    ..phMax = r.phMax
    ..avoid = r.avoid
    ..note = r.note
    ..longNote = r.longNote
    ..fertilizer = r.fertilizer
    ..treatment = r.treatment;
}

class PaymentRow {
  const PaymentRow(this.at, this.farmer, this.plan, this.amount, this.ref, this.status, {this.uid = ''});
  final DateTime at;
  final String farmer, plan, ref, status, uid;
  final int amount;
}

class Alert {
  const Alert(this.sent, this.title, this.type, this.target, this.reached, this.opened, this.status);
  final String sent, title, type, target, reached, opened, status;
}

class Audit {
  const Audit(this.when, this.admin, this.action, this.area, this.details, this.ip);
  final String when, admin, action, area, details, ip;
}

class AdminState extends ChangeNotifier {
  factory AdminState({AdminAuth? auth, ReviewService? reviews, AdminService? remote}) {
    const api = AppConfig.apiBaseUrl;
    final a = auth ?? (AppConfig.dummyAuth ? DummyAdminAuth() : FirebaseAdminAuth());
    return AdminState._(
      a,
      remote ?? (AppConfig.dummyAdmin ? null : AdminService(url: api, devicesUrl: AppConfig.dummyDevice ? '' : AppConfig.rtdbUrl, headers: a.headers)),
      reviews ?? (AppConfig.dummyExpert ? null : ReviewService(url: api, headers: a.headers)),
    );
  }
  AdminState._(this.auth, this.remote, this.reviews) {
    if (AppConfig.dummyData) _sample();
    if (live) {
      for (final list in [farmers, devices, applications, activeOfficers, rules, alerts, audit, payments]) {
        list.clear();
      }
    }
    if (reviews != null) {
      scans.clear();
      scansWaiting = 0;
    }
  }

  final AdminAuth auth;

  /// Null = the sample data of the design.
  final AdminService? remote;
  bool get live => remote != null;
  bool failed = false, loaded = false, _refreshing = false;
  Map<String, LiveReading>? readings;

  /// The device on A07, when it is a real one.
  FieldDevice? openDevice;

  /// Reads everything again. Keeps the last data when the server does not answer.
  Future<void> refresh() async {
    if (!live || _refreshing) return;
    _refreshing = true;
    try {
      final d = await remote!.load();
      update(() {
        void put<X>(List<X> list, List<X> now) => list
          ..clear()
          ..addAll(now);
        put(farmers, d.farmers);
        put(applications, d.officers);
        put(activeOfficers, [
          for (final o in d.officers)
            if (o.status == 'Active') ActiveOfficer(o.name, o.areas, o.rating == null ? 'New' : '${o.rating} (${o.reviews})', '${o.visits}', lkr(o.earnings), sample: o.sample),
        ]);
        put(payments, d.payments);
        // The same objects stay, because one can be open in the editor.
        final old = {for (final r in rules) r.crop: r};
        put(rules, [for (final r in d.rules) old[r.crop]?.like(r) ?? r]);
        put(alerts, d.alerts);
        put(audit, d.audit);
        readings = d.readings;
        put(devices, [
          for (final f in d.farmers)
            if (f.deviceId case final id?) _device(f, id, d.readings?[id]),
        ]);
        failed = false;
        loaded = true;
      });
    } catch (_) {
      update(() => failed = true);
    } finally {
      _refreshing = false;
    }
  }

  static FieldDevice _device(Farmer f, String id, LiveReading? r) =>
      FieldDevice(id, f.name, f.field, f.district, f.device, r == null ? '–' : agoText(DateTime.now().difference(r.at)), r?.moisture == null ? '–' : '${r!.moisture!.round()}%', '${r?.runs ?? '–'}', r?.firmware ?? '–');

  /// Runs an action on the server, then shows the new state. Throws when the server says no.
  Future<void> _act(Future<void> Function(AdminService s) run) async {
    await run(remote!);
    await refresh();
  }

  Future<void> setSuspended(Farmer f, bool on) async {
    if (live) return _act((s) => s.setSuspended(f.uid, on));
    update(() {
      f.account = on ? 'Suspended' : 'Active';
      log(on ? 'Suspended farmer' : 'Activated farmer', 'Farmers', f.name);
    });
  }

  Future<void> saveRule(CropRule r, {required bool isNew}) async {
    if (live) return _act((s) => s.saveRule(r));
    update(() {
      if (isNew) rules.add(r);
      log(isNew ? 'Added crop rule' : 'Updated crop rule', 'Crop Rules', r.crop);
    });
  }

  /// Returns how many farmers got it.
  Future<int> broadcast({required String title, required String message, required String type, required String target, String value = ''}) async {
    var n = 0;
    await _act((s) async => n = await s.broadcast(title: title, message: message, type: type, target: target, value: value));
    return n;
  }

  /// Null = sample scans.
  final ReviewService? reviews;
  bool reviewsFailed = false, _loading = false;

  Future<void> loadReviews() async {
    if (reviews == null || _loading) return;
    _loading = true;
    try {
      final now = await reviews!.waiting();
      update(() {
        // Keep the same object for a scan that is open on the screen.
        final old = {for (final s in scans) (s.id, s.order, s.question): s};
        scans
          ..clear()
          ..addAll([for (final s in now) old[(s.id, s.order, s.question)] ?? s]);
        scansWaiting = scans.length;
        reviewsFailed = false;
      });
    } catch (_) {
      update(() => reviewsFailed = true);
    } finally {
      _loading = false;
    }
  }

  bool signedIn = false;

  /// Throws a [SignInError].
  Future<void> signIn(String email, String password) async {
    await auth.signIn(email, password);
    if (live) {
      await refresh();
      if (failed) throw const SignInError('Could not reach the AgriNex server. Please try again.');
    }
    signedIn = true;
  }

  /// True when this browser is still signed in.
  Future<bool> restore() async {
    if (!await auth.restore()) return false;
    if (live) await refresh();
    return signedIn = !failed;
  }

  Future<void> signOut() async {
    signedIn = false;
    try {
      await auth.signOut();
    } catch (_) {
      // Firebase was never started.
    }
  }
  final farmers = <Farmer>[];
  final devices = <FieldDevice>[];
  final applications = <Application>[];
  final activeOfficers = <ActiveOfficer>[];
  final scans = <ReviewScan>[];
  final rules = <CropRule>[];
  final alerts = <Alert>[];
  final audit = <Audit>[];
  final payments = <PaymentRow>[];
  int scansWaiting = AppConfig.dummyData ? 7 : 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Every admin action is written to the audit log.
  void log(String action, String area, String details) => audit.insert(0, Audit('Just now', 'Mathujan Vimalaraja', action, area, details, '–'));

  Future<void> decide(Application a, {required bool approve, String reason = ''}) async {
    if (live) return _act((s) => s.decide(a.uid, approve: approve, reason: reason));
    update(() {
        a.status = approve ? 'Active' : 'Rejected';
        a.reason = reason;
        if (approve) activeOfficers.insert(0, ActiveOfficer(a.name, a.areas, 'New', '0', 'LKR 0'));
        log(approve ? 'Approved officer' : 'Rejected officer', 'Soil Officers', a.name);
      });
  }

  /// Throws when the answer could not be sent; the scan then stays in the list.
  Future<void> sendAnswer(ReviewScan s, String disease, String advice) async {
    if (s.id != null) await reviews!.answer(s.id!, disease, advice);
    answer(s, disease);
  }

  void answer(ReviewScan s, String disease) => update(() {
        scans.remove(s);
        if (scansWaiting > 0) scansWaiting--;
        if (!live) log('Answered scan', 'Leaf Doctor', '$disease · ${s.farmer}');
      });

  void _sample() {
    payments.addAll([
      PaymentRow(DateTime(2026, 10, 22), 'Asvinitha Thevaraja', 'Soil Report', 150, 'PH-839201901', 'Paid'),
      PaymentRow(DateTime(2026, 10, 21), 'Ruwan J.', 'Smart Farm', 1500, 'PH-839198822', 'Failed'),
      PaymentRow(DateTime(2026, 10, 20), 'Nimal Bandara', 'Farmer Group', 1000, 'PH-839180044', 'Refunded'),
      PaymentRow(DateTime(2026, 10, 19), 'Mogith Chandrakumar', 'Smart Farm', 1500, 'PH-839201847', 'Paid'),
    ]);
    farmers.addAll([
      Farmer('Mogith Chandrakumar', '+94 77 123 4567', 'Nuwara Eliya', 'Smart Farm', 'Online', '24 Jan 2026', 'Active'),
      Farmer('Asvinitha Thevaraja', '+94 71 826 1043', 'Nuwara Eliya', 'Soil Report', 'No device', '18 Feb 2026', 'Active'),
      Farmer('Rubashalini Rubarajan', '+94 76 445 8391', 'Nuwara Eliya', 'Smart Farm', 'Offline', '04 Mar 2026', 'Active'),
      Farmer('Dilani Silva', '+94 72 309 5521', 'Kandy', 'Farmer Group', 'Online', '22 Apr 2026', 'Active'),
      Farmer('Ruwan Jayasinghe', '+94 70 118 9042', 'Ampara', 'Free', 'No device', '10 May 2026', 'Suspended'),
      Farmer('Malini Perera', '+94 77 340 0918', 'Matale', 'Smart Farm', 'Online', '28 Jun 2026', 'Active'),
      Farmer('Nimal Bandara', '+94 71 992 4072', 'Polonnaruwa', 'Soil Report', 'No device', '13 Jul 2026', 'Active'),
    ]);
    devices.addAll(const [
      FieldDevice('AGX-2041', 'Mogith Chandrakumar', 'Field 1', 'Nuwara Eliya', 'Online', '2 min ago', '42%', '1', 'v1.8.4'),
      FieldDevice('AGX-1882', 'Rubashalini Rubarajan', 'North paddy', 'Nuwara Eliya', 'Offline', '3 hrs ago', '18%', '0', 'v1.8.2'),
      FieldDevice('AGX-2209', 'Dilani Silva', 'Home garden', 'Kandy', 'Online', '1 min ago', '56%', '1', 'v1.8.4'),
      FieldDevice('AGX-1756', 'Nimal Bandara', 'Paddy 2', 'Polonnaruwa', 'Online', '4 min ago', '61%', '0', 'v1.8.3'),
      FieldDevice('AGX-1944', 'Malini Perera', 'Pepper field', 'Matale', 'Offline', '1 day ago', '—', '0', 'v1.7.9'),
      FieldDevice('AGX-2290', 'Ravi Fernando', 'Field A', 'Kurunegala', 'Online', '2 min ago', '47%', '3', 'v1.8.4'),
    ]);
    applications.addAll([
      Application('Ruwan Bandara', 'Matale', 'Diploma in Soil Science', '22 Oct 2026', '+94 76 518 2290', 'Matale, Dambulla'),
      Application('Chamari Jayawardena', 'Badulla', 'BSc Agriculture', '21 Oct 2026', '+94 71 220 7743', 'Badulla, Bandarawela'),
      Application('Tharindu Wickramasinghe', 'Kegalle', 'NVQ Level 5 · Agriculture', '20 Oct 2026', '+94 77 610 3358', 'Kegalle'),
      Application('Ishara Gunasekara', 'Ratnapura', 'Diploma in Agriculture', '19 Oct 2026', '+94 70 482 9015', 'Ratnapura, Balangoda'),
    ]);
    activeOfficers.addAll(const [
      ActiveOfficer('Renujaan Ravichandran', 'Nuwara Eliya, Kandapola', '4.8 (86)', '124', 'LKR 18,000'),
      ActiveOfficer('Kasun Perera', 'Kandapola', '4.6 (54)', '78', 'LKR 13,500'),
      ActiveOfficer('Malini Fernando', 'Nanu Oya', '4.9 (112)', '151', 'LKR 21,000'),
    ]);
    scans.addAll(const [
      ReviewScan('Potato Early Blight', '54%', 'Nuwara Eliya', '20 Oct', 20, Img.early, 'Mogith Chandrakumar'),
      ReviewScan('Leaf Spot', '48%', 'Kurunegala', '22 Oct', 22, Img.spot, 'Ravi Fernando'),
      ReviewScan('Powdery Mildew', '61%', 'Kandy', '21 Oct', 21, Img.mildew, 'Dilani Silva'),
      ReviewScan('Potato Late Blight', '52%', 'Badulla', '21 Oct', 21, Img.late, 'Kavindu Senanayake'),
      ReviewScan('Healthy / unknown', '44%', 'Matale', '20 Oct', 20, Img.healthy, 'Malini Perera'),
      ReviewScan('Bacterial Wilt', '58%', 'Ampara', '19 Oct', 19, Img.wilt, 'Ruwan Jayasinghe'),
    ]);
    const t = 'Remove infected leaves. Avoid overhead watering. Follow local agriculture officer advice for fungicide use.';
    const f = "Use compost before planting. Apply the recommended NPK amount based on the farmer's soil report.";
    rules.addAll([
      CropRule('Potato', 'Solanaceae', 40, 60, 5.2, 6.5, 'Tomato, Chilli, Brinjal', 'Follow with a legume', longNote: 'Wait two seasons before planting another Solanaceae crop. Follow with a legume.', fertilizer: f, treatment: t),
      CropRule('Green gram', 'Fabaceae', 35, 55, 6.0, 7.5, 'Beans, Cowpea', 'Adds nitrogen to soil', fertilizer: f, treatment: t),
      CropRule('Maize', 'Poaceae', 45, 65, 5.8, 7.0, 'Sweet corn', 'Use after a legume', fertilizer: f, treatment: t),
      CropRule('Cabbage', 'Brassicaceae', 55, 70, 6.0, 7.5, 'Broccoli, Radish', 'Avoid same family for 2 seasons', fertilizer: f, treatment: t),
      CropRule('Carrot', 'Apiaceae', 45, 65, 6.0, 6.8, 'Celery, Parsley', 'Follow a leafy crop', fertilizer: f, treatment: t),
    ]);
    alerts.addAll(const [
      Alert('21 Oct · 4:20 PM', 'High humidity warning', 'Disease', 'Nuwara Eliya', '164', '78%', 'Sent'),
      Alert('20 Oct · 8:00 AM', 'App maintenance complete', 'General', 'All farmers', '1,242', '64%', 'Sent'),
      Alert('14 Oct · 6:15 AM', 'Heavy rain in Western Province', 'Weather', '3 districts', '388', '82%', 'Sent'),
    ]);
    audit.addAll(const [
      Audit('22 Oct · 10:42 AM', 'Mathujan Vimalaraja', 'Approved officer', 'Soil Officers', 'Ruwan Bandara', '112.134.22.18'),
      Audit('22 Oct · 10:15 AM', 'Hasini Wijesinghe', 'Updated crop rule', 'Crop Rules', 'Potato moisture target', '112.134.28.04'),
      Audit('22 Oct · 9:48 AM', 'Nuwan K.', 'Reset device', 'Devices', 'AGX-2041', '175.157.18.92'),
      Audit('21 Oct · 4:20 PM', 'Mathujan Vimalaraja', 'Sent broadcast', 'Alerts', 'High humidity warning', '112.134.22.18'),
      Audit('21 Oct · 2:11 PM', 'Nuwan K.', 'Suspended farmer', 'Farmers', 'Account FR-8821', '175.157.18.92'),
    ]);
  }
}

AdminState admin = AdminState();
