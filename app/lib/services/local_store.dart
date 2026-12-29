import 'package:shared_preferences/shared_preferences.dart';

/// Small texts that stay on the phone after the app is closed.
abstract class LocalStore {
  String? read(String key);
  Future<void> write(String key, String? value);
}

/// Forgets everything. For tests and design checks.
class MemoryStore implements LocalStore {
  final values = <String, String>{};
  @override
  String? read(String key) => values[key];
  @override
  Future<void> write(String key, String? value) async => value == null ? values.remove(key) : values[key] = value;
}

class PhoneStore implements LocalStore {
  PhoneStore._(this._prefs);
  final SharedPreferences _prefs;
  static Future<PhoneStore> open() async => PhoneStore._(await SharedPreferences.getInstance());
  @override
  String? read(String key) => _prefs.getString(key);
  @override
  Future<void> write(String key, String? value) => value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
