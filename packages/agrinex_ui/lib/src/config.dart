/// The dummy / real switch.
///
/// `true`  = use dummy data (no Firebase, PayHere, model or device needed).
/// `false` = use the real service.
///
/// Set everything at once:
///   flutter run --dart-define=USE_DUMMY=false
/// Or switch one service at a time while the others stay dummy:
///   flutter run --dart-define=DUMMY_AUTH=false
class AppConfig {
  AppConfig._();

  static const bool useDummy = bool.fromEnvironment('USE_DUMMY', defaultValue: true);

  /// Firebase phone OTP sign-in.
  static const bool dummyAuth = bool.fromEnvironment('DUMMY_AUTH', defaultValue: useDummy);

  /// PayHere checkout.
  static const bool dummyPayments = bool.fromEnvironment('DUMMY_PAYMENTS', defaultValue: useDummy);

  /// Cloud Firestore data.
  static const bool dummyData = bool.fromEnvironment('DUMMY_DATA', defaultValue: useDummy);

  /// ESP32 device through the Realtime Database.
  static const bool dummyDevice = bool.fromEnvironment('DUMMY_DEVICE', defaultValue: useDummy);

  /// Trained crop and Leaf Doctor models.
  static const bool dummyModels = bool.fromEnvironment('DUMMY_MODELS', defaultValue: useDummy);

  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000');
}

/// Thrown when a switch is set to real but that service has no keys or code yet.
class NotConnectedException implements Exception {
  const NotConnectedException(this.service);
  final String service;
  @override
  String toString() => '$service is not connected yet.';
}
