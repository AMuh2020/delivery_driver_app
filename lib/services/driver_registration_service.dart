import 'dart:convert';
import 'dart:io';
import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:http/http.dart' as http;

class DriverRegistrationService {
  // Use singleton pattern like other services
  static final DriverRegistrationService _instance = DriverRegistrationService._internal();
  
  DriverRegistrationService._internal();
  
  factory DriverRegistrationService() {
    return _instance;
  }

  final String _baseUrl = globals.serverUrl;
  final SharedPreferencesService _prefs = SharedPreferencesService();

  // Check registration status for a phone number
  Future<String> checkRegistrationStatus(String phoneNumber) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/driver/registration-status?phone_number=$phoneNumber'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['status'] ?? 'not_found';
      } else {
        throw Exception('Failed to check registration status');
      }
    } catch (e) {
      print('Error checking registration status: $e');
      return 'not_found';
    }
  }
  
  // Registration Stage 1: Account creation
  Future<bool> registerStage1({
    required String phoneNumber,
    required String password,
    required bool termsAccepted,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/driver/sign-up/stage-1/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
          'password': password,
          'terms_accepted': termsAccepted,
        }),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        // Store phone number and password locally
        await _prefs.setString('registration_phone', phoneNumber);
        await _prefs.setString('registration_password', password);
        await _prefs.setString('registration_stage', 'otp_verification');
        return true;
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Registration failed');
      }
    } catch (e) {
      print('Registration Stage 1 error: $e');
      rethrow;
    }
  }
  
  // Verify OTP
  Future<bool> verifyOtp({
    required String phoneNumber,
    required String otp,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/driver/sign-up/verify-otp/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
          'otp': otp,
        }),
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final uniqueCode = data['unique_registration_code'];
        
        if (uniqueCode != null) {
          await _prefs.setString('unique_registration_code', uniqueCode);
          await _prefs.setString('registration_stage', 'personal_details');
          return true;
        }
        return false;
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'OTP verification failed');
      }
    } catch (e) {
      print('OTP verification error: $e');
      rethrow;
    }
  }
  
  // Resend OTP
  Future<bool> resendOtp(String phoneNumber) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/driver/sign-up/stage-1/resend-otp/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
        }),
      );
      
      if (response.statusCode == 200) {
        return true;
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to resend OTP');
      }
    } catch (e) {
      print('Resend OTP error: $e');
      rethrow;
    }
  }
  
  // Registration Stage 2: Personal details
  Future<bool> registerStage2({
    required String fullName,
    required DateTime dateOfBirth,
    required String address,
  }) async {
    try {
      final uniqueCode = _prefs.getString('unique_registration_code');
      if (uniqueCode == null) {
        throw Exception('No registration code found');
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/api/driver/sign-up/stage-2/$uniqueCode'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'full_name': fullName,
          'date_of_birth': dateOfBirth.toIso8601String(),
          'address': address,
        }),
      );
      
      if (response.statusCode == 200) {
        // Store personal details locally
        await _prefs.setString('registration_full_name', fullName);
        await _prefs.setString('registration_dob', dateOfBirth.toIso8601String());
        await _prefs.setString('registration_address', address);
        await _prefs.setString('registration_stage', 'kyc');
        return true;
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to save personal details');
      }
    } catch (e) {
      print('Registration Stage 2 error: $e');
      rethrow;
    }
  }
  
  // Registration Stage 3: KYC document upload
  Future<bool> registerStage3({
    required String documentType,
    required File documentImage,
  }) async {
    try {
      final uniqueCode = _prefs.getString('unique_registration_code');
      if (uniqueCode == null) {
        throw Exception('No registration code found');
      }

      final uri = Uri.parse('$_baseUrl/api/driver/sign-up/stage-3/$uniqueCode');
      final request = http.MultipartRequest('POST', uri);
      
      request.fields['document_type'] = documentType;
      request.files.add(
        await http.MultipartFile.fromPath('document_image', documentImage.path),
      );
      
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        // Registration completed - clear all temporary data
        await clearRegistrationData();
        return true;
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to upload document');
      }
    } catch (e) {
      print('Registration Stage 3 error: $e');
      rethrow;
    }
  }
  
  // Get registration data for continuing incomplete registration
  Future<Map<String, dynamic>> getRegistrationData(String uniqueCode) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/driver/sign-up/data/$uniqueCode'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to fetch registration data');
      }
    } catch (e) {
      print('Get registration data error: $e');
      rethrow;
    }
  }
  
  // Continue existing registration for a phone number
  Future<bool> continueExistingRegistration(String phoneNumber) async {
    try {
      // This would typically fetch the unique code and current stage from server
      // For now, we'll check if we have local data
      final stage = await getNextStage();
      if (stage != 'none') {
        return true;
      }
      
      // If no local data, we need to fetch from server based on phone number
      final status = await checkRegistrationStatus(phoneNumber);
      if (status == 'incomplete') {
        // Server should provide the unique code and stage
        // For now, simulate this
        await _prefs.setString('registration_phone', phoneNumber);
        await _prefs.setString('registration_stage', 'personal_details');
        return true;
      }
      
      return false;
    } catch (e) {
      print('Continue existing registration error: $e');
      rethrow;
    }
  }
  
  // Check if there's an incomplete registration
  Future<bool> hasIncompleteRegistration() async {
    final stage = _prefs.getString('registration_stage');
    return stage != null && stage != 'completed';
  }
  
  // Get the next stage to continue
  Future<String> getNextStage() async {
    final stage = _prefs.getString('registration_stage');
    return stage ?? 'none';
  }
  
  // Get stored phone number
  String? getPhoneNumber() {
    return _prefs.getString('registration_phone');
  }
  
  // Get stored full name
  String? getFullName() {
    return _prefs.getString('registration_full_name');
  }
  
  // Get stored date of birth
  DateTime? getDateOfBirth() {
    final dobString = _prefs.getString('registration_dob');
    if (dobString != null) {
      return DateTime.parse(dobString);
    }
    return null;
  }
  
  // Get stored address
  String? getAddress() {
    return _prefs.getString('registration_address');
  }
  
  // Clear all registration data
  Future<void> clearRegistrationData() async {
    await _prefs.setString('registration_phone', '');
    await _prefs.setString('registration_password', '');
    await _prefs.setString('registration_stage', '');
    await _prefs.setString('unique_registration_code', '');
    await _prefs.setString('registration_full_name', '');
    await _prefs.setString('registration_dob', '');
    await _prefs.setString('registration_address', '');
  }
}
