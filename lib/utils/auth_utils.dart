import 'dart:convert';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';

 Future<void> setUserDetails(SharedPreferencesService prefs, Map<String, dynamic> data) async {
  print('Setting user details: $data');
  
  // Extract token from multiple possible keys
  final token = data['auth_token'] ?? data['token'];
  // Extract user ID from multiple possible keys
  final userId = data['user_id'] ?? data['id'] ?? data['user']?['id'] ?? data['user']?['user_id'];
  
  await prefs.setString('username', data['username']?.toString() ?? data['user']?['username']?.toString() ?? '');
  await prefs.setString('auth_token', token?.toString() ?? '');
  await prefs.setString('user_id', userId?.toString() ?? '');
  await prefs.setString('phone_number', data['phone_number']?.toString() ?? data['phone']?.toString() ?? '');
  await prefs.setString('email', data['email']?.toString() ?? '');
}

Future<void> clearUserDetails(SharedPreferencesService prefs) async {
  await prefs.remove('username');
  await prefs.remove('auth_token');
  await prefs.remove('user_id');
  // await prefs.remove('driver_id');
  await prefs.remove('phone_number');
  await prefs.remove('email');
}