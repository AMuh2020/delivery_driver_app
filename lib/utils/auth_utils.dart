import 'dart:convert';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';

Future<void> setUserDetails(SharedPreferencesService prefs, Map<String, dynamic> data) async {
  print('Setting user details: $data');
  await prefs.setString('username', data['username'] ?? '');
  await prefs.setString('auth_token', data['auth_token'] ?? '');
  await prefs.setString('user_id', data['user_id']?.toString() ?? '');
  // await prefs.setString('driver_id', data['driver_id']?.toString() ?? '');
  await prefs.setString('phone_number', data['phone_number'] ?? '');
  await prefs.setString('email', data['email'] ?? '');
}

Future<void> clearUserDetails(SharedPreferencesService prefs) async {
  await prefs.remove('username');
  await prefs.remove('auth_token');
  await prefs.remove('user_id');
  // await prefs.remove('driver_id');
  await prefs.remove('phone_number');
  await prefs.remove('email');
}