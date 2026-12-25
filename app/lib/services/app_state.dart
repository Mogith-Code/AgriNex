import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'dummy_data.dart';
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
    update(() => scans = [Scan(r.name, 'Today · Field 1', r.healthy ? 'Treated' : 'Watching', leafImage, r.screen), ...scans]);
  }

  Future<void> analyseCrops() async {
    advice = await services.crops.recommend(season: season, lastCrop: lastCrop, reading: hasDevice ? device.reading : noReading, report: useReport ? report : null);
    notifyListeners();
  }

  Future<void> analyseLeaf() async {
    leaf = await services.leaf.classify(leafImage);
    if (!unlimitedScans) freeScansUsed++;
    notifyListeners();
  }
}

/// One app state for the whole app. Tests replace it with a fresh one.
AppState app = AppState();
