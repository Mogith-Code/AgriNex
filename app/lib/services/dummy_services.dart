import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'dummy_data.dart';
import 'models.dart';
import 'services.dart';
import 'watering_rules.dart';

/// DUMMY sign-in. The code is always 123456. The officer's number opens the officer app.
class DummyAuth implements AuthService {
  static const code = '123456';
  static const officerPhone = '712345678';
  @override
  Future<void> sendCode(String phone) => Future.delayed(const Duration(milliseconds: 400));
  @override
  Future<Role?> verify(String phone, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (code != DummyAuth.code) return null;
    return phone.replaceAll(RegExp(r'\D'), '').endsWith(officerPhone) ? Role.officer : Role.farmer;
  }
}

/// DUMMY checkout. Card is accepted; mobile wallet is declined, so both screens can be shown.
class DummyPayments implements PaymentService {
  @override
  Future<PaymentResult> pay({required String item, required int amount, required String method}) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return method == 'Card' ? const PaymentResult(true, receipt: 'AGR-104829') : const PaymentResult(false);
  }
}

/// DUMMY Wi-Fi setup. Every password works.
class DummySetup implements DeviceSetup {
  @override
  Future<List<(String, int)>> networks() async => const [('Mogith_Home', -48), ('Dialog 4G', -63), ('Farm_Office', -79)];
  @override
  Future<bool> connect(String ssid, String password) async => true;
}

/// DUMMY field device. Runs the same watering rules as the ESP32.
class DummyDevice extends DeviceService {
  DummyDevice() {
    _rules.runs = 1;
  }
  static const _litresPerMin = 3.5;
  final _rules = WateringRules();
  final _clock = Stopwatch()..start();
  Timer? _timer;
  double _moisture = 42, _litres = 35, _runLitres = 0, _start = 42;

  @override
  bool get isDummy => true;
  @override
  bool get online => true;
  @override
  int? get rssi => -55;
  @override
  String get firmware => 'v1.8.4';
  @override
  bool get resting => _rules.resting(_clock.elapsed);
  @override
  double get litresThisRun => _runLitres;
  @override
  double get startMoisture => _start;
  @override
  Duration get left => _rules.left(_clock.elapsed);

  @override
  Reading get reading => Reading(
      moisture: _moisture, ph: 6.4, soilTemp: 21, airTemp: 24, humidity: 78,
      pump: _rules.pumpOn, mode: _rules.mode.wire, litresToday: _litres, pumpRuns: _rules.runs, target: (_rules.min, _rules.max));

  void _apply() {
    final was = _rules.pumpOn;
    _rules.decide(_moisture, _clock.elapsed);
    if (_rules.pumpOn && !was) {
      _start = _moisture;
      _runLitres = 0;
    }
    if (_rules.pumpOn) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } else {
      _timer?.cancel();
      _timer = null;
    }
    notifyListeners();
  }

  void _tick() {
    _moisture = math.min(100, _moisture + .03);
    _litres += _litresPerMin / 60;
    _runLitres += _litresPerMin / 60;
    _apply();
  }

  @override
  Future<CommandResult> waterNow({int minutes = 10}) async {
    _rules.setMode(PumpMode.manualOn, _clock.elapsed, minutes: minutes);
    _apply();
    return _rules.pumpOn ? CommandResult.done : CommandResult.refused;
  }

  @override
  Future<CommandResult> stop() => setAuto(false);

  @override
  Future<CommandResult> setAuto(bool on) async {
    _rules.setMode(on ? PumpMode.auto : PumpMode.manualOff, _clock.elapsed);
    _apply();
    return CommandResult.done;
  }

  @override
  Future<CommandResult> setTarget(int min, int max) async {
    _rules
      ..min = min
      ..max = max;
    _apply();
    return CommandResult.done;
  }

  @override
  bool get lessWater => _rules.less;
  @override
  Future<CommandResult> setLessWater(bool on) async {
    _rules.less = on;
    _apply();
    return CommandResult.done;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// DUMMY crop advice: fixed sample answer from the design. Phase 3 adds the rule-based ranker.
class DummyCrops implements CropService {
  @override
  Future<CropAdvice> recommend({required String season, required String lastCrop, required Reading reading, SoilReport? report}) async {
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    return const CropAdvice(source: 'demo', crops: [
      CropResult('Green gram', 92, Img.greenGram, ['Adds nitrogen after potato', 'Not affected by bacterial wilt', 'Suits your soil pH 6.4']),
      CropResult('Maize', 87, Img.maize, ['Different family from potato', 'Good for the Maha season']),
      CropResult('Beans', 81, Img.beans, ['Helps restore soil nitrogen', 'Good for Nuwara Eliya']),
    ], avoid: ['Tomato', 'Chilli', 'Brinjal'], avoidReason: 'Same family as potato; they share soil diseases.', plan: DummyData.plan);
  }

  static const _fertilizer = [('Before planting', 'Compost', '1,000 kg'), ('At planting', 'TSP', '35 kg'), ('After 3 weeks', 'MOP', '15 kg')];
  @override
  CropDetail detail(String crop) => switch (crop) {
        'Maize' => const CropDetail(days: '90–110 days', water: 'Medium', returns: 'Good', helps: ['Uses the nitrogen left in the soil', 'Breaks the potato disease cycle', 'Good for the Maha season'], fertilizer: _fertilizer, tips: 'Plant this Maha. Use healthy seed. Do not let water stand in the field.'),
        'Beans' => const CropDetail(days: '55–65 days', water: 'Medium', returns: 'Good', helps: ['Adds nitrogen to the soil', 'Breaks the potato disease cycle', 'Good for Nuwara Eliya'], fertilizer: _fertilizer, tips: 'Plant this Maha. Use healthy seed. Do not let water stand in the field.'),
        _ => const CropDetail(days: '60–70 days', water: 'Low', returns: 'Good', helps: ['Adds nitrogen to the soil', 'Breaks the potato disease cycle', 'Needs less water than maize'], fertilizer: _fertilizer, tips: 'Plant this Maha. Use healthy seed. Keep 30 cm between rows. Do not let water stand in the field.'),
      };
}

/// DUMMY Leaf Doctor: a fixed answer for each sample leaf photo.
/// Nothing leaves the phone. The answer screen (F54) uses the sample scan.
class DummyExpert implements ExpertService {
  @override
  Future<String?> ask(LeafResult? result, Uint8List photo, {required String field, required String farmer, required String district}) async => null;
  @override
  Future<void> followUp(String id, String question) async {}
  @override
  Future<List<ExpertCase>> cases() async => const [];
  @override
  Future<Uint8List> photo(String id) async => Uint8List(0);
}

class DummyLeafDoctor implements LeafDoctorClassifier {
  @override
  Future<LeafResult> classify(String image, {Uint8List? bytes}) async {
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    // Never name a disease for a real photo without a trained model.
    if (bytes != null) return LeafResult.notChecked;
    return switch (image) {
      Img.healthy => const LeafResult('Healthy leaf', 96, source: 'demo'),
      Img.early => const LeafResult('Potato Early Blight', 54, second: 'Potato Late Blight', secondConfidence: 39, fungal: true, source: 'demo'),
      _ => const LeafResult('Potato Late Blight', 91, fungal: true, source: 'demo'),
    };
  }
}
