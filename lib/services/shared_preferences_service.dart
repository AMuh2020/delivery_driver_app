import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';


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

  Future<bool> setString(String key, String value) async {
    return await _prefs.setString(key, value);
  }

  // Store JSON data as string
  Future<bool> setJson(String key, Map<String, dynamic> value) async {
    try {
      final jsonString = jsonEncode(value);
      return await _prefs.setString(key, jsonString);
    } catch (e) {
      print('Error encoding JSON for key $key: $e');
      return false;
    }
  }

  // Read JSON data from string
  Map<String, dynamic>? getJson(String key) {
    try {
      final jsonString = _prefs.getString(key);
      if (jsonString != null) {
        return jsonDecode(jsonString) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error decoding JSON for key $key: $e');
      return null;
    }
  }

  // Clear stored order details
  Future<bool> clearOrderDetails() async {
    try {
      await _prefs.remove('current_order_details');
      await _prefs.remove('current_order_id');
      await _prefs.remove('driver_state');
      await _prefs.remove('order_start_time');
      return true;
    } catch (e) {
      print('Error clearing order details: $e');
      return false;
    }
  }

  // Store driver state
  Future<bool> setDriverState(String state) async {
    try {
      return await _prefs.setString('driver_state', state);
    } catch (e) {
      print('Error storing driver state: $e');
      return false;
    }
  }

  // Get driver state
  String? getDriverState() {
    return _prefs.getString('driver_state');
  }

  // Store order ready state
  Future<bool> setOrderReadyForPickup(bool isReady) async {
    try {
      return await _prefs.setBool('order_ready_for_pickup', isReady);
    } catch (e) {
      print('Error storing order ready state: $e');
      return false;
    }
  }

  // Get order ready state
  bool getOrderReadyForPickup() {
    return _prefs.getBool('order_ready_for_pickup') ?? false;
  }

  // Store order start time
  Future<bool> setOrderStartTime(DateTime time) async {
    try {
      return await _prefs.setString('order_start_time', time.toIso8601String());
    } catch (e) {
      print('Error storing order start time: $e');
      return false;
    }
  }

  // Get order start time
  DateTime? getOrderStartTime() {
    try {
      final timeString = _prefs.getString('order_start_time');
      if (timeString != null) {
        return DateTime.parse(timeString);
      }
      return null;
    } catch (e) {
      print('Error parsing order start time: $e');
      return null;
    }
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