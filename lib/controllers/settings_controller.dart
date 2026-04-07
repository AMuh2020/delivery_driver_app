import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/profile_auth_service.dart';
import 'package:delivery_driver_app/models/user_profile.dart';
import 'package:delivery_driver_app/providers/auth_provider.dart';

class SettingsController extends ChangeNotifier {
  final ProfileAuthService _profileAuthService = ProfileAuthService();
  final AuthProvider _authProvider = AuthProvider();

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
    await _authProvider.logout();
    // GoRouter handles the redirect automatically via refreshListenable
  }
}
