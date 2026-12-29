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

  /// `false` = Firebase sign-in with Google or email (and email for the admin panel).
  static const bool dummyAuth = bool.fromEnvironment('DUMMY_AUTH', defaultValue: useDummy);

  /// `true` = the phone app signs in with an SMS code (F06, F07) instead of Google and email.
  /// Real SMS need a paid Firebase plan, so this is for later.
  static const bool phoneSignIn = bool.fromEnvironment('PHONE_SIGN_IN');

  /// PayHere checkout through the backend at [apiBaseUrl].
  static const bool dummyPayments = bool.fromEnvironment('DUMMY_PAYMENTS', defaultValue: useDummy);

  /// Cloud Firestore data.
  static const bool dummyData = bool.fromEnvironment('DUMMY_DATA', defaultValue: useDummy);

  /// ESP32 device through the Realtime Database.
  static const bool dummyDevice = bool.fromEnvironment('DUMMY_DEVICE', defaultValue: useDummy);

  /// Leaf Doctor model, and crop advice unless DUMMY_CROPS says otherwise.
  static const bool dummyModels = bool.fromEnvironment('DUMMY_MODELS', defaultValue: useDummy);

  /// Leaf Doctor. `false` uses the trained model in app/assets/models.
  static const bool dummyLeaf = bool.fromEnvironment('DUMMY_LEAF', defaultValue: dummyModels);

  /// `true` = sample leaf photos, `false` = the phone's camera, gallery and QR scanner.
  static const bool dummyCamera = bool.fromEnvironment('DUMMY_CAMERA', defaultValue: useDummy);

  /// "Ask an expert" through the backend at [apiBaseUrl].
  static const bool dummyExpert = bool.fromEnvironment('DUMMY_EXPERT', defaultValue: useDummy);

  /// `false` = notifications from the backend, and push messages when the sign-in is real too.
  static const bool dummyNotices = bool.fromEnvironment('DUMMY_NOTICES', defaultValue: useDummy);

  /// Soil officers, bookings and soil reports. `false` = through the backend.
  static const bool dummyBookings = bool.fromEnvironment('DUMMY_BOOKINGS', defaultValue: useDummy);

  /// Admin panel: farmers, officers, payments, crop rules and broadcasts. `false` = through the backend.
  static const bool dummyAdmin = bool.fromEnvironment('DUMMY_ADMIN', defaultValue: useDummy);

  /// Crop advice from the backend at [apiBaseUrl].
  static const bool dummyCrops = bool.fromEnvironment('DUMMY_CROPS', defaultValue: dummyModels);

  /// Address of the Realtime Database, or of the local simulator (http://localhost:8200).
  static const String rtdbUrl = String.fromEnvironment('RTDB_URL');
  static const String deviceId = String.fromEnvironment('DEVICE_ID', defaultValue: 'AGX-2041');

  /// The device's own address while the phone is on the device's setup Wi-Fi.
  static const String deviceSetupUrl = String.fromEnvironment('DEVICE_SETUP_URL', defaultValue: 'http://192.168.4.1');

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
