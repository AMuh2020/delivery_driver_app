import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';
import 'package:delivery_driver_app/utils/auth_utils.dart' as auth_utils;

class AuthProvider extends ChangeNotifier {
  // Use a singleton pattern for global access
  static final AuthProvider _instance = AuthProvider._internal();
  factory AuthProvider() => _instance;
  
  AuthProvider._internal() {
    _initialVerification();
  }

  final SharedPreferencesService _prefs = SharedPreferencesService();
  final AuthApiService _authApiService = AuthApiService();
  
  bool _isLoggedIn = false;
  bool _isInitializing = true;
  
  bool get isLoggedIn => _isLoggedIn;
  bool get isInitializing => _isInitializing;

  Future<void> _initialVerification() async {
    final token = _prefs.getString('auth_token');
    if (token == null || token.isEmpty) {
      _isLoggedIn = false;
      _isInitializing = false;
      notifyListeners();
      return;
    }

    try {
      // Attempt token verify and profile fetch
      await _authApiService.checkLoginWithToken();
      _isLoggedIn = true;
      print('Token verification successful on startup');
    } catch (e) {
      print('Token verification failed on startup: $e');
      _isLoggedIn = false;
      // Optionally clear token here to force re-login
      // await auth_utils.clearUserDetails(_prefs);
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }


  Future<Map<String, dynamic>> login(String identifier, String password) async {
    try {
      final response = await _authApiService.login(false, credentials: {
        'identifier': identifier,
        'password': password,
      });
      
      _isLoggedIn = true;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoggedIn = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _authApiService.signout();
    } catch (e) {
      print('Logout error: $e');
    } finally {
      await auth_utils.clearUserDetails(_prefs);
      _isLoggedIn = false;
      notifyListeners();
    }
  }
}
