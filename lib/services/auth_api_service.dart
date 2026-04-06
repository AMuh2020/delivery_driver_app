import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/utils/auth_utils.dart' as auth_utils;
import 'package:http/http.dart' as http;


class AuthApiService {
  // Use a private static instance to follow the Singleton pattern
  static final AuthApiService _instance = AuthApiService._internal();

  // A private constructor to prevent direct instantiation
  AuthApiService._internal();

  // A factory constructor to return the singleton instance
  factory AuthApiService() {
    return _instance;
  }

  final String _baseUrl = globals.serverUrl;

  // SharedPreferences instance
  final SharedPreferencesService _prefs = SharedPreferencesService();

  // Login with identifier (phone number) and password
  Future<Map<String, dynamic>> login(bool isTokenLogin, {Map<String, String>? credentials}) async {
    final fcmToken = _prefs.getString('fcm_token');
    print('Normal login, sending FCM token: $fcmToken');
    print('Logging in with identifier: ${credentials?['identifier']}');
    print("base url $_baseUrl");
    Map<String, dynamic> data;
    String? authToken;
    if (isTokenLogin) {
      authToken = _prefs.getString('auth_token');
      data = {
        'fcm_token': fcmToken,
      };
    } else {
      data = {
        'identifier': credentials?['identifier'],
        'password': credentials?['password'],
        'user_type': 'driver',
        'fcm_token': fcmToken ?? '',
      };
    }
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/users/sign-in/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          if (isTokenLogin && authToken != null)
            'Authorization': 'Token $authToken',
        },
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 5));
      final responseData = jsonDecode(response.body);
      print('response body ${response.body}');
      // FIREBASE LOG LOGIN RESPONSE
      // await FirebaseAnalytics.instance.logEvent(
      //   name: 'login_attempt',
      //   parameters: {
      //     'identifier': credentials?['identifier'] ?? 'token_login',
      //     'status_code': response.statusCode,
      //     'response': response.body,
      //   },
      // );
      if (response.statusCode == 200) {
        await auth_utils.setUserDetails(_prefs, responseData);
        return responseData;
      } else {
        if (response.statusCode == 401) {
          print('Invalid credentials');
          throw InvalidCredentialsException('Your phone number or password is incorrect');
        } else {
          // await logLoginError(
          // isTokenLogin ? authToken! : credentials?['identifier'] ?? 'unknown',
          //   'Login failed with status code ${response.statusCode}',
          //   {
          //     'response_data': responseData,
          //   },
          // );
          throw AuthException('Authentication failed: ${responseData['detail'] ?? 'Unknown error'}');
        }
      }
    } on SocketException {
      throw NetworkException('Cannot connect to the server');
    } on TimeoutException {
      throw NetworkException('Connection timed out');
    } catch (e) {
      if (e is AuthException) {
        print("rethrowing auth exception");
        rethrow; // Re-throw known auth exceptions
      } else {
        print("rethrowing unknown exception");
        throw Exception('An error occurred: ${e.toString()}'); // Handle other exceptions
      }
    }
  }

  // Check if the user is logged in with an auth token
  Future<Map<String, dynamic>> checkLoginWithToken() async {
    final authToken = _prefs.getString('auth_token');

    if (authToken == null) {
      throw Exception('No auth token found');
    }
    print('TOKEN LOGIN, SENDING ${_prefs.getString('fcm_token')}');
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/users/token-auth/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Token $authToken',
        },
        body: jsonEncode({
          'fcm_token': _prefs.getString('fcm_token'),
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body);
        await auth_utils.setUserDetails(_prefs, parsed);
        return parsed;
      } else {
        throw Exception('Token authentication failed');
      }
    } on SocketException {
      throw NetworkException('Cannot connect to the server');
    } on TimeoutException {
      throw NetworkException('Connection timed out');
    } catch (e) {
      if (e is AuthException) {
        rethrow; // Re-throw known auth exceptions
      } else {
        throw Exception('An error occurred: ${e.toString()}'); // Handle other exceptions
      }
    }
  }

  // Sign out the user
  Future<void> signout() async {
    final authToken = _prefs.getString('auth_token');

    if (authToken == null) {
      return; // No user to sign out
    }

    try {
      await http.post(
        Uri.parse('$_baseUrl/api/users/sign-out/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8', 
          'Authorization': 'Token $authToken',
        },
      ).timeout(const Duration(seconds: 5));
    } catch (e) {
      // The app should proceed with local sign-out even if the server call fails
      print('Failed to sign out from server: $e');
    } finally {
      // Always clear local user data
      await auth_utils.clearUserDetails(_prefs);
    }
  }

  // Request OTP for registration
  Future<void> requestOtp(String phoneNumber) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/users/otp/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{
          'phone_number': phoneNumber,
          'action': 'send',
        }),
      );

      if (response.statusCode != 200) {
        final errorData = jsonDecode(response.body);
        throw AuthException(errorData['message'] ?? "Failed to send OTP");
      }
    } on SocketException {
      throw NetworkException('Cannot connect to the server');
    } on TimeoutException {
      throw NetworkException('Connection timed out');
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException("An error occurred: ${e.toString()}");
    }
  }

  // Verify the OTP provided by the user
  Future<void> verifyOtp(String otp, String phoneNumber) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/users/otp/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{
          'phone_number': phoneNumber,
          'otp': otp,
          'action': 'verify',
        }),
      );

      if (response.statusCode != 200) {
        final errorData = jsonDecode(response.body);
        throw AuthException(errorData['message'] ?? "Invalid OTP");
      }
    } on SocketException {
      throw NetworkException('Cannot connect to the server');
    } on TimeoutException {
      throw NetworkException('Connection timed out');
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException("An error occurred: ${e.toString()}");
    }
  }


  // Complete the registration process
  Future<void> completeRegistration({
    required String firstName,
    required String lastName,
    required String phoneNumber,
    required String password,
  }) async {
    final fcmToken = _prefs.getString('fcm_token');
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/users/driver/sign-up/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String?>{
          'first_name': firstName,
          'last_name': lastName,
          'phone_number': phoneNumber,
          'password': password,
          'fcm_token': fcmToken,
          'user_type': 'DRIVER', // Fixed case to match schema
        }),
      );
      print("response body ${response.body}");
      if (response.statusCode != 201) {
        final errorData = jsonDecode(response.body);
        throw AuthException(errorData['message'] ?? "Registration failed");
      }
    } on SocketException {
      throw NetworkException('Cannot connect to the server');
    } on TimeoutException {
      throw NetworkException('Connection timed out');
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException("An error occurred: ${e.toString()}");
    }
  }
}

// custom exception auth exception for handling API errors
class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}

class NetworkException extends AuthException {
  NetworkException(String message) : super(message);
}

class InvalidCredentialsException extends AuthException {
  InvalidCredentialsException(String message) : super(message);
}
