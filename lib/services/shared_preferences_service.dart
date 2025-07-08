import 'package:shared_preferences/shared_preferences.dart';


class SharedPreferencesService {
  // Use a private static instance to follow the Singleton pattern
  static final SharedPreferencesService _instance = SharedPreferencesService._internal();

  // A private constructor to prevent direct instantiation
  SharedPreferencesService._internal();

  // A factory constructor to return the singleton instance
  factory SharedPreferencesService() {
    return _instance;
  }

  // The SharedPreferences instance itself
  late SharedPreferences _prefs;

  // An async method to initialize the SharedPreferences instance
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    print("SharedPreferences instance initialized.");
  }

  // --- Helper methods for reading and writing data ---

  // Read a string value
  String? getString(String key) {
    return _prefs.getString(key);
  }

  // Write a string value
  Future<bool> setString(String key, String value) async {
    return await _prefs.setString(key, value);
  }

  // Read a boolean value
  bool? getBool(String key) {
    return _prefs.getBool(key);
  }

  // Write a boolean value
  Future<bool> setBool(String key, bool value) async {
    return await _prefs.setBool(key, value);
  }

  // Read an integer value
  int? getInt(String key) {
    return _prefs.getInt(key);
  }

  // Write an integer value
  Future<bool> setInt(String key, int value) async {
    return await _prefs.setInt(key, value);
  }

  // Read a double value
  double? getDouble(String key) {
    return _prefs.getDouble(key);
  }

  // Write a double value
  Future<bool> setDouble(String key, double value) async {
    return await _prefs.setDouble(key, value);
  }

  // Read a string list
  List<String>? getStringList(String key) {
    return _prefs.getStringList(key);
  }

  // Write a string list
  Future<bool> setStringList(String key, List<String> value) async {
    return await _prefs.setStringList(key, value);
  }
  // --- Helper methods for managing preferences ---

  // Check if a key exists
  bool containsKey(String key) {
    return _prefs.containsKey(key);
  }
  // Remove a specific key
  Future<bool> remove(String key) async {
    return await _prefs.remove(key);
  }

  // Clear all data
  Future<bool> clear() async {
    return await _prefs.clear();
  }
}