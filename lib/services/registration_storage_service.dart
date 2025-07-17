import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/registration_data.dart';

class RegistrationStorageService {
  static const String _registrationDataKey = 'registration_data';
  static const String _authTokenKey = 'auth_token';
  static const String _uniqueRegistrationCodeKey = 'unique_registration_code';
  static const String _lastStageCompletedKey = 'last_stage_completed';

  // Save registration data
  Future<void> saveRegistrationData(RegistrationData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_registrationDataKey, json.encode(data.toJson()));
  }

  // Load registration data
  Future<RegistrationData?> loadRegistrationData() async {
    final prefs = await SharedPreferences.getInstance();
    final dataString = prefs.getString(_registrationDataKey);
    
    if (dataString != null) {
      final dataMap = json.decode(dataString);
      return RegistrationData.fromJson(dataMap);
    }
    
    return null;
  }

  // Save unique registration code
  Future<void> saveUniqueRegistrationCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_uniqueRegistrationCodeKey, code);
  }

  // Get unique registration code
  Future<String?> getUniqueRegistrationCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_uniqueRegistrationCodeKey);
  }

  // Save last completed stage
  Future<void> saveLastStageCompleted(String stage) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastStageCompletedKey, stage);
  }

  // Get last completed stage
  Future<String?> getLastStageCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastStageCompletedKey);
  }

  // Save auth token
  Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_authTokenKey, token);
  }

  // Get auth token
  Future<String?> getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_authTokenKey);
  }

  // Clear registration data (after successful completion)
  Future<void> clearRegistrationData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_registrationDataKey);
    await prefs.remove(_uniqueRegistrationCodeKey);
    await prefs.remove(_lastStageCompletedKey);
  }

  // Clear all data (sign out)
  Future<void> clearAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  // Check if there's an incomplete registration
  Future<bool> hasIncompleteRegistration() async {
    final code = await getUniqueRegistrationCode();
    final stage = await getLastStageCompleted();
    
    return code != null && stage != null && stage != 'stage_3';
  }

  // Update specific field in registration data
  Future<void> updateRegistrationField(String field, dynamic value) async {
    RegistrationData? currentData = await loadRegistrationData();
    currentData ??= RegistrationData();
    
    switch (field) {
      case 'phone_number':
        currentData = currentData.copyWith(phoneNumber: value);
        break;
      case 'password':
        currentData = currentData.copyWith(password: value);
        break;
      case 'full_name':
        currentData = currentData.copyWith(fullName: value);
        break;
      case 'date_of_birth':
        currentData = currentData.copyWith(dateOfBirth: value);
        break;
      case 'address':
        currentData = currentData.copyWith(address: value);
        break;
      case 'document_type':
        currentData = currentData.copyWith(documentType: value);
        break;
      case 'document_image_path':
        currentData = currentData.copyWith(documentImagePath: value);
        break;
      case 'terms_accepted':
        currentData = currentData.copyWith(termsAccepted: value);
        break;
    }
    
    await saveRegistrationData(currentData);
  }
}
