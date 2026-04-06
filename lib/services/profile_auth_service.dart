import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/models/user_profile.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProfileApiException implements Exception {
  final String message;
  ProfileApiException(this.message);

  @override
  String toString() => message;
}

class ProfileAuthService {
  static final ProfileAuthService _instance = ProfileAuthService._internal();

  // Private constructor for singleton pattern
  ProfileAuthService._internal();

  // Factory constructor to return the singleton instance
  factory ProfileAuthService() {
    return _instance;
  }
  final String _baseUrl = globals.serverUrl;

  // SharedPreferences instance
  final SharedPreferencesService _prefs = SharedPreferencesService();

  // Fetch user profile
  Future<UserProfile> getUserProfile() async {
    final authToken = _prefs.getString('auth_token');
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/users/driver/profile/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Token $authToken',
        },
      ).timeout(const Duration(seconds: 10));
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body) as Map<String, dynamic>;
        return UserProfile.fromJson(parsed);
      } else {
        throw ProfileApiException('Failed to load driver profile');
      }
    } catch (e) {
      print('Error fetching driver profile: $e');
      throw Exception('Error fetching driver profile: $e');
    }
  }

  // Update user profile
  Future<void> updateUserProfile(Map<String, dynamic> profileData) async {
    final authToken = _prefs.getString('auth_token');
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/api/users/driver/profile/'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Token $authToken',
        },
        body: jsonEncode(profileData),
      ).timeout(const Duration(seconds: 10));
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      if (response.statusCode == 200) {
        // Profile updated successfully
        final parsed = jsonDecode(response.body) as Map<String, dynamic>;
        print('Profile updated: $parsed');
      } else {
        throw ProfileApiException('Failed to update driver profile');
      }
    } catch (e) {
      print('Error updating driver profile: $e');
      throw Exception('Error updating driver profile: $e');
    }
  }
}