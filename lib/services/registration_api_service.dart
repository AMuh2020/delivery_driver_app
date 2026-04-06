import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:delivery_driver_app/globals.dart' as globals;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  
  ApiException(this.message, [this.statusCode]);
  
  @override
  String toString() => message;
}

class RegistrationApiService {
  final String baseUrl = '${globals.serverUrl}/api/users';
  
  // Check registration status for a phone number
  Future<Map<String, dynamic>> checkRegistrationStatus(String phoneNumber) async {
    try {
      final uri = Uri.parse('$baseUrl/registration-status?phone_number=$phoneNumber');
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw ApiException('Failed to check registration status', response.statusCode);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Sign-up Stage 1: Account creation
  Future<Map<String, dynamic>> signUpStage1({
    required String phoneNumber,
    required String password,
    required bool termsAccepted,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-up/stage-1/');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
          'password': password,
          'terms_accepted': termsAccepted,
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Sign-up failed',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Verify OTP
  Future<Map<String, dynamic>> verifyOtp({
    required String phoneNumber,
    required String otp,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/otp/');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
          'otp': otp,
          'action': 'verify',
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'OTP verification failed',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Resend OTP
  Future<Map<String, dynamic>> resendOtp(String phoneNumber) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-up/stage-1/resend-otp/');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Failed to resend OTP',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Sign-up Stage 2: Personal details
  Future<Map<String, dynamic>> signUpStage2({
    required String uniqueRegistrationCode,
    required String fullName,
    required DateTime dateOfBirth,
    required String address,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-up/stage-2/$uniqueRegistrationCode');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'full_name': fullName,
          'date_of_birth': dateOfBirth.toIso8601String(),
          'address': address,
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Failed to save personal details',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Sign-up Stage 3: KYC document upload
  Future<Map<String, dynamic>> signUpStage3({
    required String uniqueRegistrationCode,
    required String documentType,
    required File documentImage,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-up/stage-3/$uniqueRegistrationCode');
      final request = http.MultipartRequest('POST', uri);
      
      request.fields['document_type'] = documentType;
      request.files.add(
        await http.MultipartFile.fromPath('document_image', documentImage.path),
      );
      
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Failed to upload document',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Get registration data for continuing incomplete registration
  Future<Map<String, dynamic>> getRegistrationData(String uniqueRegistrationCode) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-up/data/$uniqueRegistrationCode');
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Failed to fetch registration data',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
  
  // Sign in
  Future<Map<String, dynamic>> signIn({
    required String phoneNumber,
    required String password,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/sign-in');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'phone_number': phoneNumber,
          'password': password,
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return responseData;
      } else {
        throw ApiException(
          responseData['message'] ?? 'Sign-in failed',
          response.statusCode,
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
}
