import 'package:agrinex_ui/agrinex_ui.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'account.dart';
import 'dummy_data.dart';
import 'dummy_services.dart';
import 'http_crops.dart' show ApiException;
import 'leaf_photo.dart';
import 'local_store.dart';
import 'models.dart';
import 'services.dart';

/// What the app remembers while it is open.
class AppState extends ChangeNotifier {
  AppState({Services? services, LocalStore? store, DateTime Function()? clock}) : services = services ?? Services(), store = store ?? MemoryStore(), _clock = clock ?? DateTime.now {
    if (AppConfig.dummyData) {
      officers = DummyData.officers;
    }
    _sampleOfficer();
    _newAccount(demo: AppConfig.dummyData);
    device.addListener(_watchDevice);
  }
  final Services services;
  final LocalStore store;
  final DateTime Function() _clock;
  DeviceService get device => services.device;

  // Account
  bool signedIn = false;
  Role role = Role.farmer;
  String phone = AppConfig.dummyAuth ? '77 123 4567' : '';
  bool codeError = false;

  /// Who is signed in. The saved data of this phone is kept under it.
  String accountId = '';
  String name = '';

  /// The sample farmer of the design, with sample payments, scans and notifications.
  bool demo = false;

  /// The sample account lives on the day of the design until the first own payment.
  bool sampleTime = false;
  DateTime now() {
    final t = _clock(), d = DummyData.today;
    return sampleTime ? DateTime(d.year, d.month, d.day, t.hour, t.minute) : t;
  }

  double landAcres = 1.2;

  /// True when F17 was opened with "Add field", without a device.
  bool addingField = false;

  /// True from the profile screen until the first visit to Home.
  bool settingUp = false;
  String district = 'Nuwara Eliya';
  Set<String> mainCrops = {'Potato', 'Beans'};
  String get firstName => name.split(' ').first;

  // Plan and payment
  String plan = 'Smart Farm';
  bool planYearly = false;

  /// The day of the next payment. Null for the Free plan.
  DateTime? renewsAt;
  String chosenPlan = 'Smart Farm';
  bool yearly = false;
  String payMethod = 'Card';
  String payError = '';
  List<Payment> payments = [];

  /// The payment on the receipt screen. Null = the newest one that worked.
  Payment? openPayment;
  Payment? get receipt => openPayment ?? payments.where((p) => p.ok).firstOrNull;
  int freeScansUsed = 0;
  String _scanMonth = '';

  /// Seasons in which the free crop advice was used.
  Set<String> adviceUsed = {};
  bool get canGetAdvice => plan != 'Free' || !adviceUsed.contains(seasonKey(season, now()));
  bool get scansLeft => unlimitedScans || freeScansLeft() > 0;
  int get payAmount => planNamed(chosenPlan).amount(yearly: yearly);
  bool get unlimitedScans => plan != 'Free';

  // Device and field
  bool hasDevice = true;
  String fieldName = 'Field 1, Potato plot';

  /// "Field 1 · Potato plot"
  String get fieldTitle => fieldName.trim().isEmpty ? 'Field 1' : fieldName.trim().replaceFirst(', ', ' · ');

  /// "Field 1", for small places.
  String get fieldShort {
    final s = fieldTitle.split(' · ').first;
    return s.length > 16 ? '${s.substring(0, 15)}…' : s;
  }

  /// From the QR code on the device box.
  String deviceId = AppConfig.deviceId;

  // Right Crop
  bool useReport = false;
  String season = 'Maha', lastCrop = 'Potato';
  SoilReport report = const SoilReport();
  CropAdvice? advice;
  String openCrop = 'Green gram';
  bool hasCropPlans = false;

  /// The plan saved on F38. Null shows the sample plans.
  List<PlanSeason>? savedPlan;
  Officer? officer;

  /// Chosen on F42.
  DateTime visitDay = DateTime(2026, 10, 24);
  String visitTime = '11:00 AM', visitNotes = 'Potato was harvested last week';

  /// The farmer's visits, newest first, and the one on F43. Null shows what was chosen on F42.
  List<FarmerRequest> myVisits = [];
  FarmerRequest? openVisit;

  /// The report on F45. Null shows the sample.
  SentReport? newReport;

  // Leaf Doctor
  String leafImage = Img.late;
  LeafResult? leaf;

  /// The plant the farmer chose, as the model names it.
  String leafPlant = 'potato';

  /// The farmer's own photo. Null while a sample photo is used.
  Uint8List? leafBytes;
  PhotoProblem? photoProblem;

  /// The scan shown on F53 and F54. Null shows the sample.
  Scan? openScan;
  int freeScansLeft() => (freeScansPerMonth - (_scanMonth == _month ? freeScansUsed : 0)).clamp(0, freeScansPerMonth);
  String get _month => '${now().year}-${now().month}';
  bool reduceWatering = true;

  // Lists
  List<Scan> scans = [];
  List<Officer> officers = [];

  /// The soil officer's lists. [visits] are accepted, [doneVisits] have a report.
  List<FarmerRequest> requests = [], visits = [], doneVisits = [];
  List<SentReport> sentReports = [];

  /// The signed-in soil officer. Null with the sample officer.
  OfficerAccount? me;

  /// True when officers and visits come from the backend.
  bool get liveVisits => services.visits != null;
  FarmerRequest? openRequest;
  List<Notice> notices = [];
  int get newNotices => notices.where((n) => !n.read && sameDay(n.at, now())).length;
  Map<String, bool> alerts = {'Watering alerts': true, 'Soil warnings': true, 'Device offline': true, 'Disease risk': true, 'Payment updates': false};

  void update(VoidCallback change) {
    change();
    _save();
    notifyListeners();
  }

  void _sampleOfficer() {
    final sample = AppConfig.dummyData && !liveVisits;
    requests = sample ? List.of(DummyData.requests) : [];
    visits = sample ? DummyData.visits : [];
    doneVisits = [];
    sentReports = sample ? List.of(DummyData.sentReports) : [];
    me = null;
    openRequest = null;
  }

  // ---------- Account ----------

  static String _digits(String phone) => phone.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0'), '');
  String get _key => 'account.$accountId';

  /// The starting point of an account: the sample farmer, or an empty one on the Free plan.
  void _newAccount({required bool demo}) {
    this.demo = sampleTime = demo;
    name = demo ? 'Mogith Chandrakumar' : '';
    district = 'Nuwara Eliya';
    mainCrops = demo ? {'Potato', 'Beans'} : {};
    lastCrop = 'Potato';
    landAcres = demo ? 1.2 : 1;
    plan = demo ? 'Smart Farm' : 'Free';
    chosenPlan = 'Smart Farm';
    planYearly = yearly = false;
    renewsAt = demo ? DateTime(2026, 11, 19) : null;
    payments = demo ? DummyData.payments : [];
    notices = demo ? DummyData.notices : [];
    scans = demo ? List.of(DummyData.scans) : [];
    openPayment = null;
    openScan = null;
    myReports = [];
    openReport = null;
    payError = '';
    freeScansUsed = demo ? freeScansPerMonth : 0;
    _scanMonth = _month;
    adviceUsed = {};
    hasDevice = demo;
    hasCropPlans = demo;
    savedPlan = null;
    advice = null;
    useReport = false;
    myVisits = [];
    visitNotes = liveVisits ? '' : 'Potato was harvested last week';
    openVisit = null;
    newReport = null;
    report = const SoilReport();
    settingUp = false;
    fieldName = demo || !liveVisits ? 'Field 1, Potato plot' : 'Field 1';
    alerts = {'Watering alerts': true, 'Soil warnings': true, 'Device offline': true, 'Disease risk': true, 'Payment updates': false};
  }

  void _save() {
    if (!signedIn || role != Role.farmer) return;
    store.write(
        _key,
        jsonEncode({
          'phone': phone, 'demo': demo, 'sampleTime': sampleTime, 'name': name, 'district': district, 'landAcres': landAcres, 'mainCrops': [...mainCrops], 'lastCrop': lastCrop,
          'plan': plan, 'planYearly': planYearly, 'renewsAt': renewsAt?.toIso8601String(), 'payments': payments, 'notices': notices.take(50).toList(),
          'freeScansUsed': freeScansUsed, 'scanMonth': _scanMonth, 'adviceUsed': [...adviceUsed], 'hasDevice': hasDevice, 'deviceId': deviceId, 'fieldName': fieldName, 'alerts': alerts, 'settingUp': settingUp,
        }));
  }

  bool _read() {
    final text = store.read(_key);
    if (text == null) return false;
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      _newAccount(demo: j['demo'] as bool);
      List<Map<String, dynamic>> list(String k) => (j[k] as List).cast<Map<String, dynamic>>();
      sampleTime = j['sampleTime'] as bool;
      name = j['name'] as String;
      if (j['phone'] case final String p when p.isNotEmpty) phone = p;
      district = j['district'] as String;
      landAcres = (j['landAcres'] as num).toDouble();
      mainCrops = {...(j['mainCrops'] as List).cast<String>()};
      lastCrop = j['lastCrop'] as String;
      plan = planNamed(j['plan'] as String).name;
      planYearly = j['planYearly'] as bool;
      renewsAt = DateTime.tryParse(j['renewsAt'] as String? ?? '');
      payments = list('payments').map(Payment.fromJson).toList();
      notices = list('notices').map(Notice.fromJson).toList();
      freeScansUsed = j['freeScansUsed'] as int;
      _scanMonth = j['scanMonth'] as String;
      adviceUsed = {...(j['adviceUsed'] as List).cast<String>()};
      hasDevice = j['hasDevice'] as bool;
      deviceId = j['deviceId'] as String;
      device.use(deviceId);
      fieldName = j['fieldName'] as String;
      alerts = {...alerts, ...(j['alerts'] as Map).cast<String, bool>()};
      settingUp = j['settingUp'] as bool;
      return true;
    } catch (_) {
      // Written by another version of the app: start again instead of crashing.
      _newAccount(demo: false);
      return false;
    }
  }

  /// After the sign-in. Returns false for a new farmer, who still needs a profile.
  /// Without an [id] the phone number is the account.
  bool enter(Role role, String phone, {String? id, String name = ''}) {
    this.phone = phone;
    accountId = id ?? _digits(phone);
    this.role = role;
    codeError = false;
    var known = true;
    if (role == Role.farmer && !_read()) {
      known = AppConfig.dummyAuth && AppConfig.dummyData && accountId == DummyAuth.farmerPhone;
      _newAccount(demo: known);
      if (!known) this.name = name;
    }
    if (role == Role.officer && liveVisits) {
      _sampleOfficer();
      sampleTime = false;
      notices = [];
    }
    signedIn = true;
    if (AppConfig.dummyAuth) store.write('session', jsonEncode([phone, role.name, accountId]));
    store.write('officer', role == Role.officer ? accountId : null);
    update(() {});
    unawaited(_online());
    return known && this.name.trim().isNotEmpty;
  }

  /// Fills in the profile that this farmer saved before, on another phone. False = there is none.
  Future<bool> loadProfile() async {
    if (!liveVisits) return false;
    final who = accountId, p = await services.visits!.profile();
    if (p == null || who != accountId) return false;
    update(() {
      name = p.name;
      if (p.phone.isNotEmpty) phone = p.phone.replaceFirst(RegExp(r'^(0|\+94)'), '');
      district = p.district;
      landAcres = p.acres;
      if (p.lastCrop.isNotEmpty) lastCrop = p.lastCrop;
      if (p.deviceId case final id?) {
        deviceId = id;
        fieldName = p.fieldName;
        hasDevice = true;
        device.use(id);
      }
      settingUp = false;
    });
    unawaited(refreshAccount());
    return true;
  }

  /// True when a soil officer was signed in, but the server could not be reached at the start.
  bool startFailed = false;

  /// Opens the session of the last time. Called before the first screen, and again from F67.
  Future<void> start() async {
    startFailed = false;
    try {
      var who = await services.auth.restore().timeout(const Duration(seconds: 6));
      final auth = services.auth;
      if (who == null && auth is DummyAuth) {
        if (jsonDecode(store.read('session') ?? 'null') case [final String phone, final String role, ...final rest]) {
          final id = rest.firstOrNull as String? ?? _digits(phone);
          auth.as(id);
          who = Account(id, phone: phone, role: roleNamed(role));
        }
      }
      if (who == null) return;
      // The phone remembers a soil officer who still waits for the approval.
      if (liveVisits && (who.role == Role.officer || store.read('officer') == who.id)) {
        try {
          await enterOfficer(who).timeout(const Duration(seconds: 8));
        } catch (_) {
          startFailed = true;
        }
        return;
      }
      enter(who.role, who.phone, id: who.id, name: who.name);
    } catch (_) {
      // Not signed in, or no internet. The person can sign in again.
    }
  }

  /// The first screen after the splash.
  String get homeScreen {
    if (startFailed) return 'F67';
    if (!signedIn) return me == null ? 'F02' : 'O03';
    if (role == Role.officer) return 'O04';
    if (name.trim().isEmpty) return 'F09';
    // A paid plan must not lead to the payment again.
    if (settingUp) return plan == 'Free' ? 'F09' : 'F14';
    return hasDevice ? 'F19' : 'F20';
  }

  Future<void> signOut() async {
    final token = _pushToken;
    _pushToken = null;
    try {
      if (token != null) await services.notices.forget(token).timeout(const Duration(seconds: 5));
    } catch (_) {
      // No internet. The next person who signs in on this phone takes over its address.
    }
    try {
      await services.auth.signOut();
    } catch (_) {
      // Firebase was never started.
    }
    await store.write('session', null);
    await store.write('officer', null);
    signedIn = false;
    role = Role.farmer;
    codeError = false;
    _answers?.cancel();
    _answers = null;
    _newAccount(demo: AppConfig.dummyData);
    _sampleOfficer();
    phone = AppConfig.dummyAuth ? '77 123 4567' : '';
    accountId = '';
    applicant = null;
    notifyListeners();
  }

  // ---------- Plan and payments ----------

  /// True when the plan was paid.
  Future<bool> pay() async {
    payError = '';
    openPayment = null;
    final name = chosenPlan, year = yearly;
    final r = await services.payments.pay(item: name, amount: payAmount, method: payMethod, yearly: year, payer: (name: this.name, phone: '0${_digits(phone)}', city: district));
    if (r.payment == null && services.payments.opensPage) {
      // The server keeps failed payments in the history.
      update(() => payError = r.reason);
      unawaited(refreshAccount());
      return false;
    }
    sampleTime = false;
    final t = now();
    // Paying early for the same plan adds time after the days that are left.
    final from = plan == name && (renewsAt?.isAfter(t) ?? false) ? renewsAt! : t;
    final p = r.payment ??
        Payment(id: 'D${t.millisecondsSinceEpoch}', plan: name, yearly: year, amount: planNamed(name).amount(yearly: year), at: t, ok: r.ok, method: '$payMethod (demo)',
            receipt: r.ok ? 'AGR-${t.millisecondsSinceEpoch ~/ 1000 % 900000 + 100000}' : '', ref: r.ok ? 'DEMO' : '', from: from, to: addMonths(from, year ? 12 : 1));
    update(() {
      if (!r.ok) payError = r.reason;
      payments = [p, ...payments];
      if (r.ok) {
        _setPlan(PlanInfo(name, yearly: year, renewsAt: p.to));
        openPayment = p;
      }
    });
    if (r.ok) addNotice(Notice('pay-${p.id}', NoticeType.payment, 'Payment received: ${money(p.amount)}', p.plan, t, 'F64'));
    return r.ok;
  }

  /// Only Smart Farm has a device.
  void _setPlan(PlanInfo p) {
    plan = p.plan;
    planYearly = p.yearly;
    renewsAt = p.renewsAt;
    if (plan != 'Smart Farm') hasDevice = false;
  }

  Future<void> cancelPlan() async {
    await services.payments.cancelPlan();
    update(() => _setPlan(const PlanInfo('Free')));
  }

  /// A plan that was not paid again ends by itself.
  void checkPlan() {
    if (sampleTime || renewsAt == null || now().isBefore(renewsAt!)) return;
    final old = plan;
    update(() => _setPlan(const PlanInfo('Free')));
    addNotice(Notice('end-${mediumDate(now())}', NoticeType.payment, 'Your $old plan has ended', 'Pay again to use it', now(), 'F61', critical: true));
  }

  // ---------- Notifications ----------

  /// Shows a message on top of the open screen. Set by the running app.
  static void Function(Notice n)? onNotice;

  String? _pushToken;
  bool _wants(Notice n) => n.critical || (alerts[n.type.setting] ?? true);

  /// The list keeps everything. Only the message on the screen follows the settings.
  void addNotice(Notice n) {
    if (notices.any((x) => x.id == n.id)) return;
    update(() => notices = [n, ...notices].take(100).toList());
    if (_wants(n)) onNotice?.call(n);
  }

  /// The soil officer account that is applying or waits for the approval.
  Account? applicant;

  /// After the application was sent. The phone remembers it, so O03 opens the next time.
  Future<void> applied(OfficerAccount a) async {
    update(() => me = a);
    await store.write('officer', applicant?.id);
  }

  /// Opens the officer app with a real account. Returns its first screen, or null when this account never applied.
  Future<String?> enterOfficer(Account who) async {
    applicant = who;
    final a = await services.visits!.me();
    if (a == null) return null;
    if (!a.active) {
      await store.write('officer', who.id);
      update(() => me = a);
      return 'O03';
    }
    enter(Role.officer, a.phone.replaceFirst(RegExp(r'^(0|\+94)'), ''), id: who.id);
    update(() => me = a);
    return 'O04';
  }

  void readNotices([Notice? one]) {
    final ids = [for (final n in notices) if (!n.read && (one == null || n.id == one.id)) n.id];
    if (ids.isEmpty) return;
    update(() => notices = [for (final n in notices) ids.contains(n.id) ? n.seen() : n]);
    unawaited(services.notices.markRead(ids).catchError((_) {}));
  }

  /// Picks the scan or payment that belongs to a notification. Returns the screen to open.
  String openNotice(Notice n) {
    readNotices(n);
    if (role == Role.officer) return _officerNotice(n);
    update(() {
      if (n.type == NoticeType.booking) openVisit = myVisits.where((v) => 'answer-${v.id}' == n.id).firstOrNull;
      if (n.type == NoticeType.report) newReport = myReports.where((r) => 'report-${r.id}' == n.id).firstOrNull;
      if (n.type == NoticeType.payment) openPayment = payments.where((p) => 'pay-${p.id}' == n.id).firstOrNull;
      if (n.type == NoticeType.expert) {
        final s = scans.where((s) => 'scan-${s.expert?.id}' == n.id).firstOrNull;
        openScan = s;
        if (s != null) {
          leafImage = s.image;
          leafBytes = s.bytes;
        }
      }
    });
    return n.screen;
  }

  String _officerNotice(Notice n) {
    final r = requests.where((r) => 'booking-${r.id}' == n.id).firstOrNull;
    if (r == null) return n.id.startsWith('application-') ? 'O04' : 'O07';
    update(() => openRequest = r);
    return 'O06';
  }

  void setAlert(String name, bool on) {
    update(() => alerts[name] = on);
    _registerPhone();
  }

  void _registerPhone() {
    final t = _pushToken;
    if (t != null) unawaited(services.notices.register(t, NoticeType.values.where((n) => alerts[n.setting] ?? true)).catchError((_) {}));
  }

  /// What to do when a push message is opened. Set by the running app.
  static void Function(String screen)? onOpenPush;

  /// The server closed the session. Set by the running app.
  static void Function(String reason)? onSignedOut;

  Future<void> _online() async {
    if (role != Role.farmer && !liveVisits) return;
    try {
      _pushToken = await services.push.start(
        onMessage: refreshAccount,
        onOpen: (id) async {
          await refreshAccount();
          final n = notices.where((n) => n.id == id).firstOrNull;
          if (n != null) onOpenPush?.call(openNotice(n));
        },
        onNewToken: (t) {
          _pushToken = t;
          _registerPhone();
        },
      );
      _registerPhone();
    } catch (_) {
      // The app works without push messages.
    }
    await refreshAccount();
  }

  /// Plan, payments and notifications from the server. Quiet when there is no internet.
  Future<void> refreshAccount() async {
    if (!signedIn) return;
    if (role == Role.officer) return refreshOfficer();
    await syncProfile();
    if (!signedIn) return;
    try {
      final who = accountId, p = await services.payments.plan(), h = await services.payments.history();
      if (who != accountId || !signedIn) return; // somebody else signed in meanwhile
      if (p != null || h != null) {
        update(() {
          if (p != null) _setPlan(p);
          if (h != null) payments = h;
          sampleTime = false;
        });
      }
    } catch (_) {
      // Keep what we have.
    }
    checkPlan();
    await refreshVisits();
    await _news();
  }

  Future<void> _news() async {
    try {
      final who = accountId, news = await services.notices.fetch();
      if (who != accountId || !signedIn) return;
      if (news.any((n) => n.type == NoticeType.expert)) await refreshCases();
      for (final n in news.reversed) {
        // A read message from the server is only added, never shown again.
        n.read && !notices.any((x) => x.id == n.id) ? update(() => notices = [n, ...notices]) : addNotice(n);
      }
    } catch (_) {
      // Try again next time.
    }
  }

  // ---------- Soil officers and visits ----------

  /// All soil reports of this farmer, newest first.
  List<SentReport> myReports = [];

  /// Gives the server the profile, so officers and the admin see it. Quiet when there is no internet.
  Future<void> syncProfile() async {
    if (!liveVisits || name.trim().isEmpty) return;
    try {
      await _sendProfile();
      if (hasDevice) await services.visits!.linkDevice(deviceId, fieldName.trim());
    } on ApiException catch (e) {
      if (e.status != 403) return;
      // The admin paused this account. The device keeps watering by itself.
      await signOut();
      onSignedOut?.call(e.message);
    } catch (_) {
      // Sent again at the next refresh.
    }
  }

  Future<void> _sendProfile() => services.visits!.saveProfile(name: name.trim(), phone: phone.isEmpty ? '' : '0${_digits(phone)}', district: district, acres: landAcres, lastCrop: lastCrop);

  /// Throws when the device belongs to another farmer.
  Future<void> linkDevice() async {
    if (!liveVisits) return;
    await _sendProfile();
    await services.visits!.linkDevice(deviceId, fieldName.trim());
  }

  Future<void> refreshVisits() async {
    if (!liveVisits) return;
    try {
      final who = accountId, v = await services.visits!.myVisits(), r = await services.visits!.myReports();
      if (who != accountId || !signedIn) return;
      update(() {
        // A new report from an officer replaces the values of the last one.
        if (r.isNotEmpty && r.first.id != newReport?.id && !myReports.any((x) => x.id == r.first.id)) {
          newReport = r.first;
          report = r.first.values;
        }
        myVisits = v;
        myReports = r;
        if (openVisit != null) openVisit = v.where((x) => x.id == openVisit!.id).firstOrNull ?? openVisit;
      });
    } catch (_) {
      // Keep what we have.
    }
  }

  /// Throws when the list cannot be loaded.
  Future<void> loadOfficers() async {
    if (!liveVisits) return;
    final list = await services.visits!.officers();
    update(() => officers = list);
  }

  Future<void> book() async {
    if (!liveVisits) return;
    await _sendProfile();
    final v = await services.visits!.book((officer: officer!, day: visitDay, time: visitTime, field: fieldName.trim(), acres: landAcres, notes: visitNotes.trim()));
    update(() {
      openVisit = v;
      myVisits = [v, ...myVisits];
    });
  }

  Future<void> cancelVisit() async {
    final v = await services.visits!.cancel(openVisit!.id);
    update(() {
      openVisit = v;
      myVisits = [for (final x in myVisits) x.id == v.id ? v : x];
    });
  }

  Future<void> refreshOfficer() async {
    if (!liveVisits) return;
    try {
      final who = accountId, s = services.visits!, a = await s.me(), all = await s.requests(), sent = await s.sentReports();
      if (who != accountId || !signedIn) return;
      update(() {
        me = a ?? me;
        List<FarmerRequest> only(VisitStatus x) => [for (final r in all) if (r.status == x) r];
        requests = only(VisitStatus.requested);
        visits = only(VisitStatus.accepted);
        doneVisits = only(VisitStatus.done);
        sentReports = sent;
      });
    } catch (_) {
      // Keep what we have.
    }
    await _news();
  }

  Future<void> answerRequest(FarmerRequest r, {required bool accept}) async {
    final v = liveVisits ? await services.visits!.answer(r.id, accept: accept) : r.as(accept ? VisitStatus.accepted : VisitStatus.declined);
    bool same(FarmerRequest x) => x.id == r.id && x.name == r.name;
    update(() {
      requests = [for (final x in requests) if (!same(x)) x];
      if (accept && !visits.any(same)) visits = [...visits, v]..sort((a, b) => a.day != b.day ? a.day.compareTo(b.day) : visitTimes.indexOf(a.time) - visitTimes.indexOf(b.time));
      openRequest = v;
    });
  }

  Future<void> sendReport(FarmerRequest r, String field, SoilReport values, String notes) async {
    final s = liveVisits ? await services.visits!.sendReport(r.id, values, notes) : SentReport(r.name, field, now(), values, notes: notes);
    update(() {
      report = values;
      openReport = s;
      sentReports = [s, ...sentReports];
      if (liveVisits) {
        visits = [for (final x in visits) if (x.id != r.id) x];
        doneVisits = [...doneVisits, r.as(VisitStatus.done)];
      }
    });
  }

  /// The report on O09. Null shows the sample.
  SentReport? openReport;

  bool _wasPumping = false, _wasOnline = false;

  /// Makes notifications from what the device says while the app is open.
  void _watchDevice() {
    final d = device, r = d.reading, t = now(), day = '${t.year}-${t.month}-${t.day}';
    final finished = _wasPumping && !r.pump, lost = _wasOnline && !d.online;
    _wasPumping = r.pump;
    _wasOnline = d.online;
    if (!hasDevice || role != Role.farmer) return;
    if (lost) addNotice(Notice('offline-${t.millisecondsSinceEpoch}', NoticeType.offline, 'Device offline', fieldShort, t, 'F28', critical: true));
    if (!d.online) return;
    if (r.fault) return addNotice(Notice('fault-$day', NoticeType.soil, 'Moisture sensor problem. Watering is paused', fieldShort, t, 'F27', critical: true));
    if (finished && d.litresThisRun >= 1) addNotice(Notice('water-${t.millisecondsSinceEpoch}', NoticeType.watering, 'Watering finished: ${d.litresThisRun.round()} L used', fieldShort, t, 'F22'));
    if (r.humidity >= 75) addNotice(Notice('humid-$day', NoticeType.disease, 'High humidity: fungal disease risk', fieldShort, t, 'F21'));
    if (r.moisture < r.target.$1 && !r.pump) addNotice(Notice('dry-$day', NoticeType.soil, 'Soil moisture low in $fieldShort', fieldShort, t, 'F21'));
  }

  /// A new scan goes to the top of the history.
  void saveScan() {
    final r = leaf;
    if (r == null) return;
    final s = Scan(_scanName(r), 'Today · $fieldShort', r.healthy ? 'Treated' : 'Watching', leafImage, r.screen, bytes: leafBytes, result: r);
    update(() => scans = [s, ...scans]);
  }

  Future<void> analyseCrops() async {
    if (!canGetAdvice) throw const ApiException('You have used your free crop advice for this season.');
    advice = await services.crops.recommend(season: season, lastCrop: lastCrop, reading: hasDevice ? device.reading : noReading, report: useReport ? report : null);
    update(() {
      if (plan == 'Free') adviceUsed.add(seasonKey(season, now()));
    });
  }

  static String _scanName(LeafResult r) => r.checked ? r.name : 'Leaf photo';

  void useSample(String image) => update(() {
        leafImage = image;
        leafBytes = null;
        photoProblem = null;
        leaf = null;
      });

  /// False when the file is not a picture.
  Future<bool> setPhoto(Uint8List raw) async {
    final p = await readPhoto(raw);
    if (p == null) return false;
    update(() {
      leafBytes = p.bytes;
      photoProblem = p.problem;
      leaf = null;
    });
    return true;
  }

  /// Sends the photo of this result to the expert team.
  Future<void> askExpert() async {
    final photo = leafBytes ?? (await rootBundle.load('packages/agrinex_ui/$leafImage')).buffer.asUint8List();
    final r = leaf ?? LeafResult.notChecked;
    final id = await services.expert.ask(r, photo, field: fieldShort, farmer: name, district: district);
    final sent = Scan(_scanName(r), 'Today · $fieldShort', 'Expert reviewing', leafImage, 'F53', bytes: leafBytes, result: r,
        expert: id == null ? null : ExpertCase(id: id, sentAt: DateTime.now(), result: r));
    // The saved scan of the same photo becomes this one.
    update(() {
      openScan = sent;
      scans = [sent, ...scans.where((s) => s.result == null || !identical(s.result, r))];
    });
    _watchAnswers();
  }

  Future<void> askAgain(String question) async {
    final s = openScan!, e = s.expert!;
    await services.expert.followUp(e.id, question);
    _put(s, ExpertCase(id: e.id, sentAt: DateTime.now(), result: e.result));
    _watchAnswers();
  }

  void _put(Scan old, ExpertCase e) {
    final next = Scan(e.answer?.disease ?? old.name, old.when, e.answer == null ? 'Expert reviewing' : 'Answered', old.image, e.answer == null ? 'F53' : 'F54', bytes: old.bytes, result: old.result, expert: e);
    update(() {
      scans = [for (final s in scans) s.expert?.id == e.id ? next : s];
      if (openScan?.expert?.id == e.id) openScan = next;
    });
    if (e.answer case final a?) addNotice(Notice('scan-${e.id}', NoticeType.expert, 'Answer from an agriculture expert', a.disease, a.at, 'F54'));
  }

  Timer? _answers;
  bool _checking = false;

  /// Looks for answers while a photo waits. Push messages are faster, but need Firebase.
  void _watchAnswers() {
    final waiting = scans.any((s) => s.expert != null && s.expert!.answer == null);
    if (!waiting) {
      _answers?.cancel();
      _answers = null;
    } else {
      _answers ??= Timer.periodic(const Duration(seconds: 10), (_) => refreshCases());
    }
  }

  /// Brings back sent photos and new answers. Quiet when there is no internet.
  Future<void> refreshCases() async {
    if (_checking) return;
    _checking = true;
    try {
      for (final c in await services.expert.cases()) {
        final mine = scans.where((s) => s.expert?.id == c.id).firstOrNull;
        if (mine != null) {
          if (mine.expert!.answer == null && c.answer != null) _put(mine, c);
          continue;
        }
        // Sent before the app was closed.
        final photo = await services.expert.photo(c.id);
        final d = c.sentAt, today = sameDay(d, _clock());
        final s = Scan(_scanName(c.result), '${today ? 'Today' : shortDate(d)} · $fieldShort', 'Expert reviewing', Img.late, 'F53', bytes: photo, result: c.result, expert: c);
        update(() => scans = [s, ...scans]);
        _put(s, c);
      }
    } catch (_) {
      // Try again at the next look.
    } finally {
      _checking = false;
    }
    _watchAnswers();
  }

  @override
  void dispose() {
    _answers?.cancel();
    device.removeListener(_watchDevice);
    super.dispose();
  }

  Future<void> analyseLeaf() async {
    openScan = null;
    leaf = await services.leaf.classify(leafImage, bytes: leafBytes, plant: leafPlant);
    update(() {
      if (_scanMonth != _month) {
        _scanMonth = _month;
        freeScansUsed = 0;
      }
      // A photo that nobody could check is not counted.
      if (!unlimitedScans && leaf!.checked) freeScansUsed++;
    });
  }
}

/// One app state for the whole app. Tests replace it with a fresh one.
AppState app = AppState();
