import 'package:agrinex_ui/agrinex_ui.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dummy_data.dart';
import 'leaf_photo.dart';
import 'models.dart';
import 'services.dart';

/// What the app remembers while it is open.
class AppState extends ChangeNotifier {
  AppState({Services? services}) : services = services ?? Services() {
    if (AppConfig.dummyData) {
      scans = List.of(DummyData.scans);
      requests = List.of(DummyData.requests);
      sentReports = List.of(DummyData.sentReports);
      officers = DummyData.officers;
    }
  }
  final Services services;
  DeviceService get device => services.device;

  // Account
  bool signedIn = false;
  Role role = Role.farmer;
  String phone = AppConfig.dummyAuth ? '77 123 4567' : '';
  bool codeError = false;
  String name = AppConfig.dummyData ? 'Mogith Chandrakumar' : '';
  String district = 'Nuwara Eliya';
  Set<String> mainCrops = {'Potato', 'Beans'};
  String get firstName => name.split(' ').first;

  // Plan and payment
  String plan = 'Smart Farm';
  String chosenPlan = 'Smart Farm';
  bool yearly = false;
  String payMethod = 'Card';
  String receipt = 'AGR-104829';
  int freeScansUsed = 5;
  int get payAmount => planNamed(chosenPlan).amount(yearly: yearly);
  bool get unlimitedScans => plan != 'Free';

  // Device and field
  bool hasDevice = true;
  String fieldName = 'Field 1, Potato plot';

  /// From the QR code on the device box.
  String deviceId = AppConfig.deviceId;

  // Right Crop
  bool useReport = false;
  String season = 'Maha', lastCrop = 'Potato';
  SoilReport report = const SoilReport();
  CropAdvice? advice;
  String openCrop = 'Green gram';
  bool hasCropPlans = AppConfig.dummyData;

  /// The plan saved on F38. Null shows the sample plans.
  List<PlanSeason>? savedPlan;
  Officer? officer;
  String visitDay = 'Sat 24', visitTime = '11:00 AM';

  // Leaf Doctor
  String leafImage = Img.late;
  LeafResult? leaf;

  /// The farmer's own photo. Null while a sample photo is used.
  Uint8List? leafBytes;
  PhotoProblem? photoProblem;

  /// The scan shown on F53 and F54. Null shows the sample.
  Scan? openScan;
  int freeScansLeft() => (5 - freeScansUsed).clamp(0, 5);
  bool reduceWatering = true;

  // Lists
  List<Scan> scans = [];
  List<Officer> officers = [];
  List<FarmerRequest> requests = [];
  List<SentReport> sentReports = [];
  FarmerRequest? openRequest;
  bool notificationsRead = false;
  Map<String, bool> alerts = {'Watering alerts': true, 'Soil warnings': true, 'Device offline': true, 'Disease risk': true, 'Payment updates': false};

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void signOut() => update(() {
        signedIn = false;
        role = Role.farmer;
        codeError = false;
      });

  /// A new scan goes to the top of the history.
  void saveScan() {
    final r = leaf;
    if (r == null) return;
    final s = Scan(_scanName(r), 'Today · Field 1', r.healthy ? 'Treated' : 'Watching', leafImage, r.screen, bytes: leafBytes, result: r);
    update(() => scans = [s, ...scans]);
  }

  Future<void> analyseCrops() async {
    advice = await services.crops.recommend(season: season, lastCrop: lastCrop, reading: hasDevice ? device.reading : noReading, report: useReport ? report : null);
    notifyListeners();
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
    final id = await services.expert.ask(r, photo, field: 'Field 1', farmer: name, district: district);
    final sent = Scan(_scanName(r), 'Today · Field 1', 'Expert reviewing', leafImage, 'F53', bytes: leafBytes, result: r,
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
    final now = Scan(e.answer?.disease ?? old.name, old.when, e.answer == null ? 'Expert reviewing' : 'Answered', old.image, e.answer == null ? 'F53' : 'F54', bytes: old.bytes, result: old.result, expert: e);
    update(() {
      scans = [for (final s in scans) s.expert?.id == e.id ? now : s];
      if (openScan?.expert?.id == e.id) openScan = now;
    });
  }

  Timer? _answers;
  bool _checking = false;

  /// Looks for answers while a photo waits. Push messages replace this in a later phase.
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
        final d = c.sentAt, today = DateTime.now().difference(d).inHours < 24 && DateTime.now().day == d.day;
        final s = Scan(_scanName(c.result), '${today ? 'Today' : shortDate(d)} · Field 1', 'Expert reviewing', Img.late, 'F53', bytes: photo, result: c.result, expert: c);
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
    super.dispose();
  }

  Future<void> analyseLeaf() async {
    openScan = null;
    leaf = await services.leaf.classify(leafImage, bytes: leafBytes);
    if (!unlimitedScans) freeScansUsed++;
    notifyListeners();
  }
}

/// One app state for the whole app. Tests replace it with a fresh one.
AppState app = AppState();

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
