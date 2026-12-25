import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'dummy_services.dart';
import 'models.dart';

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
  Reading get reading;
  bool get online;

  /// Time left of a manual run.
  Duration get left;
  double get litresThisRun;
  double get startMoisture;
  void waterNow({int minutes = 10});
  void stop();
  void setAuto(bool on);
  void setTarget(int min, int max);
}

abstract class CropService {
  Future<CropAdvice> recommend({required String season, required String lastCrop, required Reading reading, SoilReport? report});
  CropDetail detail(String crop);
}

abstract class LeafDoctorClassifier {
  Future<LeafResult> classify(String imagePath);
}

class Services {
  Services({AuthService? auth, PaymentService? payments, DeviceService? device, CropService? crops, LeafDoctorClassifier? leaf})
      : auth = auth ?? (AppConfig.dummyAuth ? DummyAuth() : _NotConnected()),
        payments = payments ?? (AppConfig.dummyPayments ? DummyPayments() : _NotConnected()),
        device = device ?? (AppConfig.dummyDevice ? DummyDevice() : _OfflineDevice()),
        crops = crops ?? (AppConfig.dummyModels ? DummyCrops() : _NotConnected()),
        leaf = leaf ?? (AppConfig.dummyModels ? DummyLeafDoctor() : _NotConnected());

  final AuthService auth;
  final PaymentService payments;
  final DeviceService device;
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
  Reading get reading => const Reading(moisture: 0, ph: 0, soilTemp: 0, airTemp: 0, humidity: 0, fault: true);
  @override
  bool get online => false;
  @override
  Duration get left => Duration.zero;
  @override
  double get litresThisRun => 0;
  @override
  double get startMoisture => 0;
  @override
  void waterNow({int minutes = 10}) {}
  @override
  void stop() {}
  @override
  void setAuto(bool on) {}
  @override
  void setTarget(int min, int max) {}
}
