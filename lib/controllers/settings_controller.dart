import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/profile_auth_service.dart';
import 'package:delivery_driver_app/models/user_profile.dart';

class SettingsController extends ChangeNotifier {
  final SharedPreferencesService _prefs = SharedPreferencesService();
  final ProfileAuthService _profileAuthService = ProfileAuthService();

  UserProfile? _userProfile;
  bool _isLoading = false;
  
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;

  SettingsController() {
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    _isLoading = true;
    notifyListeners();
    try {
      _userProfile = await _profileAuthService.getUserProfile();
    } catch (e) {
      print('Error loading profile: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _prefs.clear();
    // GoRouter handles the redirect automatically via token check
  }
}
