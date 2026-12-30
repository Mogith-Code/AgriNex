import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'account.dart';
import 'dummy_services.dart';
import 'firebase_services.dart';
import 'http_account.dart';
import 'http_crops.dart';
import 'http_expert.dart';
import 'http_visits.dart';
import 'leaf_model.dart';
import 'models.dart';
import 'realtime_device.dart';

/* Every outside service has one interface with two versions:
   a dummy one (works now) and a real one (added when the keys arrive).
   `AppConfig` picks which one is used. Screens never know the difference. */

/// The person who signed in. [id] never changes; the phone number and email can.
class Account {
  const Account(this.id, {this.role = Role.farmer, this.name = '', this.phone = '', this.email = ''});
  final String id, name, phone, email;
  final Role role;
}

/// The email or the password is wrong. The screen never says which one.
class WrongPassword implements Exception {
  const WrongPassword();
  @override
  String toString() => 'Wrong email or password';
}

abstract class AuthService {
  /// Null when the person closed the Google window. [newAccount] is true on the "create account" screens.
  Future<Account?> google({bool newAccount = false, bool officer = false});

  /// Throws [WrongPassword].
  Future<Account> signIn(String email, String password);
  Future<Account> create(String email, String password);

  /// Sends a link to set a new password. Quiet when nobody has this email.
  Future<void> resetPassword(String email);

  // SMS code, only with PHONE_SIGN_IN=true.
  Future<void> sendCode(String phone);

  /// True when the phone network proved the number, so no code is needed.
  bool get verifiedByPhone => false;

  /// Returns the account, or null when the code is wrong.
  Future<Account?> verify(String phone, String code);

  /// The person who is still signed in on this phone. Null = ask to sign in.
  Future<Account?> restore();
  Future<void> signOut();

  /// The Firebase sign-in token. Null with the dummy sign-in.
  Future<String?> token();

  /// Tells our backend who is calling.
  Future<Map<String, String>> headers();
}

abstract class PaymentService {
  /// True when the farmer pays on a page outside the app.
  bool get opensPage => false;
  Future<PaymentResult> pay({required String item, required int amount, required String method, bool yearly = false, required Payer payer});

  /// The farmer does not want to wait for the payment page any longer.
  void stopWaiting() {}

  /// The plan and payments on the server. Null = the app keeps them itself (dummy).
  Future<PlanInfo?> plan() async => null;
  Future<List<Payment>?> history() async => null;
  Future<void> cancelPlan() async {}
}

abstract class NoticeService {
  Future<List<Notice>> fetch();
  Future<void> markRead(List<String> ids);

  /// This phone gets push messages of these types.
  Future<void> register(String token, Iterable<NoticeType> alerts);
  Future<void> forget(String token);
}

abstract class PushService {
  /// Asks for permission. Returns the address of this phone, or null.
  Future<String?> start({required VoidCallback onMessage, required void Function(String id) onOpen, required void Function(String token) onNewToken});
}

abstract class DeviceService extends ChangeNotifier {
  /// True for the dummy device. Screens then also show the sample charts.
  bool get isDummy => false;

  /// Listen to another device, after its QR code was scanned.
  void use(String deviceId) {}
  Reading get reading;
  bool get online;

  /// Waiting for the first message.
  bool get loading => false;

  /// When the last message came, or null when there is none.
  DateTime? get lastSeen => null;
  /// Nothing could be read since the start, because there is no internet.
  bool get noInternet => false;
  int? get rssi => null;
  String get firmware => '–';

  /// Time left of a manual run.
  Duration get left;
  double get litresThisRun;
  double get startMoisture;

  /// True while the pump rests after a 20 minute run.
  bool get resting => false;
  Future<CommandResult> waterNow({int minutes = 10});
  Future<CommandResult> stop();
  Future<CommandResult> setAuto(bool on);
  Future<CommandResult> setTarget(int min, int max);

  /// Lowers the moisture target for 2 days (high fungal risk). The device ends it by itself.
  Future<CommandResult> setLessWater(bool on);
  bool get lessWater;

  /// Ask for the newest message now.
  Future<void> refresh() async {}

  /// Hourly history, oldest first.
  Future<List<HourSummary>> history(int days) async => const [];
}

/// Gives a new device the farm's Wi-Fi (F16).
abstract class DeviceSetup {
  /// Network names with signal strength in dBm.
  Future<List<(String, int)>> networks();

  /// True when the device could join.
  Future<bool> connect(String ssid, String password);
}

abstract class CropService {
  Future<CropAdvice> recommend({required String season, required String lastCrop, required Reading reading, SoilReport? report});

  /// Null when there is no advice for this crop yet.
  CropDetail? detail(String crop);
}

abstract class LeafDoctorClassifier {
  /// Plants to choose from: name in the model -> name in the app. Empty in the demo, which shows potato only.
  Map<String, String> get plants;

  /// [bytes] is the farmer's own photo; without it [image] is a sample photo of the app.
  Future<LeafResult> classify(String image, {Uint8List? bytes, String plant = 'potato'});
}

abstract class ExpertService {
  /// Returns the case number, or null when nothing was really sent (dummy).
  Future<String?> ask(LeafResult? result, Uint8List photo, {required String field, required String farmer, required String district});
  Future<void> followUp(String id, String question);

  /// Everything this farmer has sent.
  Future<List<ExpertCase>> cases();
  Future<Uint8List> photo(String id);
}

/// What a farmer types when booking (F42).
typedef Booking = ({Officer officer, DateTime day, String time, String field, double acres, String notes});

/// Soil officers, visits and soil reports. The farmer and the officer use the same service.
typedef SavedProfile = ({String name, String phone, String district, double acres, String lastCrop, String? deviceId, String fieldName});

abstract class VisitService {
  // Farmer
  Future<void> saveProfile({required String name, required String phone, required String district, required double acres, required String lastCrop});
  Future<void> linkDevice(String deviceId, String field);

  /// The saved profile, for a farmer with a new phone. Null when there is none yet.
  Future<SavedProfile?> profile();
  Future<List<Officer>> officers();
  Future<FarmerRequest> book(Booking b);
  Future<List<FarmerRequest>> myVisits();
  Future<FarmerRequest> cancel(String id);
  Future<List<SentReport>> myReports();

  // Soil officer. [me] is null when nobody applied with this account.
  Future<OfficerAccount?> me();
  Future<OfficerAccount> apply(OfficerAccount a, Uint8List certificate);
  Future<OfficerAccount> edit(String areas, int fee);
  Future<List<FarmerRequest>> requests();
  Future<FarmerRequest> answer(String id, {required bool accept});
  Future<SentReport> sendReport(String id, SoilReport r, String notes);
  Future<List<SentReport>> sentReports();
}

/// The phone's photo gallery. Null when the farmer closes it.
typedef Gallery = Future<XFile?> Function();

class Services {
  Services._(this.auth, this.payments, this.device, this.setup, this.crops, this.leaf, this.expert, this.gallery, this.notices, this.push, this.visits);
  factory Services({AuthService? auth, PaymentService? payments, DeviceService? device, DeviceSetup? setup, CropService? crops, LeafDoctorClassifier? leaf, ExpertService? expert, Gallery? gallery, NoticeService? notices, PushService? push, VisitService? visits}) {
    const api = AppConfig.apiBaseUrl;
    final a = auth ?? (AppConfig.dummyAuth ? DummyAuth() : FirebaseSignIn());
    return Services._(
      a,
      payments ?? (AppConfig.dummyPayments ? DummyPayments() : HttpPayments(url: api, headers: a.headers)),
      device ?? (AppConfig.dummyDevice ? DummyDevice() : AppConfig.rtdbUrl.isEmpty ? _OfflineDevice() : RealtimeDevice(url: AppConfig.rtdbUrl, id: AppConfig.deviceId, token: a.token)),
      setup ?? (AppConfig.dummyDevice ? DummySetup() : HttpDeviceSetup(AppConfig.deviceSetupUrl)),
      crops ?? (AppConfig.dummyCrops ? DummyCrops() : HttpCrops(url: api, token: a.token)),
      leaf ?? (AppConfig.dummyLeaf ? DummyLeafDoctor() : LiteRtLeafDoctor()),
      expert ?? (AppConfig.dummyExpert ? DummyExpert() : HttpExpert(url: api, headers: a.headers)),
      gallery ?? (() => ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false)),
      notices ?? (AppConfig.dummyNotices ? DummyNotices() : HttpNotices(url: api, headers: a.headers)),
      // Push messages need Firebase, so they start together with the real sign-in.
      push ?? (AppConfig.dummyNotices || AppConfig.dummyAuth ? DummyPush() : FirebasePush()),
      visits ?? (AppConfig.dummyBookings ? null : HttpVisits(url: api, headers: a.headers)),
    );
  }

  final AuthService auth;
  final PaymentService payments;
  final DeviceService device;
  final DeviceSetup setup;
  final CropService crops;
  final LeafDoctorClassifier leaf;
  final ExpertService expert;
  final Gallery gallery;
  final NoticeService notices;
  final PushService push;

  /// Null = the sample officers and visits of the design.
  final VisitService? visits;
}

class _OfflineDevice extends DeviceService {
  @override
  Reading get reading => noReading;
  @override
  bool get online => false;
  @override
  Duration get left => Duration.zero;
  @override
  double get litresThisRun => 0;
  @override
  double get startMoisture => 0;
  @override
  Future<CommandResult> waterNow({int minutes = 10}) async => CommandResult.noAnswer;
  @override
  Future<CommandResult> stop() async => CommandResult.noAnswer;
  @override
  Future<CommandResult> setAuto(bool on) async => CommandResult.noAnswer;
  @override
  Future<CommandResult> setTarget(int min, int max) async => CommandResult.noAnswer;
  @override
  Future<CommandResult> setLessWater(bool on) async => CommandResult.noAnswer;
  @override
  bool get lessWater => false;
}
