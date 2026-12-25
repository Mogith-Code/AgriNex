import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'dummy_services.dart';
import 'models.dart';
import 'realtime_device.dart';

/* Every outside service has one interface with two versions:
   a dummy one (works now) and a real one (added when the keys arrive).
   `AppConfig` picks which one is used. Screens never know the difference. */

abstract class AuthService {
  Future<void> sendCode(String phone);

  /// Returns the account role, or null when the code is wrong.
  Future<Role?> verify(String phone, String code);
}

abstract class PaymentService {
  Future<PaymentResult> pay({required String item, required int amount, required String method});
}

abstract class DeviceService extends ChangeNotifier {
  /// True for the dummy device. Screens then also show the sample charts.
  bool get isDummy => false;
  Reading get reading;
  bool get online;

  /// Waiting for the first message.
  bool get loading => false;

  /// When the last message came, or null when there is none.
  DateTime? get lastSeen => null;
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
  CropDetail detail(String crop);
}

abstract class LeafDoctorClassifier {
  Future<LeafResult> classify(String imagePath);
}

class Services {
  Services({AuthService? auth, PaymentService? payments, DeviceService? device, DeviceSetup? setup, CropService? crops, LeafDoctorClassifier? leaf})
      : auth = auth ?? (AppConfig.dummyAuth ? DummyAuth() : _NotConnected()),
        payments = payments ?? (AppConfig.dummyPayments ? DummyPayments() : _NotConnected()),
        device = device ?? (AppConfig.dummyDevice ? DummyDevice() : AppConfig.rtdbUrl.isEmpty ? _OfflineDevice() : RealtimeDevice(url: AppConfig.rtdbUrl, id: AppConfig.deviceId)),
        setup = setup ?? (AppConfig.dummyDevice ? DummySetup() : HttpDeviceSetup(AppConfig.deviceSetupUrl)),
        crops = crops ?? (AppConfig.dummyModels ? DummyCrops() : _NotConnected()),
        leaf = leaf ?? (AppConfig.dummyModels ? DummyLeafDoctor() : _NotConnected());

  final AuthService auth;
  final PaymentService payments;
  final DeviceService device;
  final DeviceSetup setup;
  final CropService crops;
  final LeafDoctorClassifier leaf;
}

/// Used when a switch is `false` but the real service is not built yet.
/// It fails with a clear message; it never shows dummy data as real.
class _NotConnected implements AuthService, PaymentService, CropService, LeafDoctorClassifier {
  @override
  Future<void> sendCode(String phone) async => throw const NotConnectedException('Firebase sign-in');
  @override
  Future<Role?> verify(String phone, String code) async => throw const NotConnectedException('Firebase sign-in');
  @override
  Future<PaymentResult> pay({required String item, required int amount, required String method}) async => throw const NotConnectedException('PayHere');
  @override
  Future<CropAdvice> recommend({required String season, required String lastCrop, required Reading reading, SoilReport? report}) async => throw const NotConnectedException('The crop model');
  @override
  CropDetail detail(String crop) => throw const NotConnectedException('The crop model');
  @override
  Future<LeafResult> classify(String imagePath) async => throw const NotConnectedException('The Leaf Doctor model');
}

class _OfflineDevice extends DeviceService {
  @override
  Reading get reading => const Reading(moisture: double.nan, ph: double.nan, soilTemp: double.nan, airTemp: double.nan, humidity: double.nan);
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
}
