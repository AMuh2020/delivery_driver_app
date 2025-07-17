import 'dart:io';
import 'package:flutter/material.dart';
import '../models/registration_data.dart';
import '../services/registration_api_service.dart';
import '../services/registration_storage_service.dart';

class RegistrationProvider extends ChangeNotifier {
  final RegistrationApiService _apiService = RegistrationApiService();
  final RegistrationStorageService _storageService = RegistrationStorageService();

  RegistrationData _registrationData = RegistrationData();
  bool _isLoading = false;
  String? _errorMessage;

  // Getters
  RegistrationData get registrationData => _registrationData;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Update loading state
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Update error message
  void _setError(String? error) {
    _errorMessage = error;
    notifyListeners();
  }

  // Load registration data from storage
  Future<void> loadRegistrationData() async {
    final savedData = await _storageService.loadRegistrationData();
    if (savedData != null) {
      _registrationData = savedData;
      notifyListeners();
    }
  }

  // Update registration data field
  Future<void> updateField(String field, dynamic value) async {
    await _storageService.updateRegistrationField(field, value);
    await loadRegistrationData();
  }

  // Check registration status
  Future<RegistrationStatus> checkRegistrationStatus(String phoneNumber) async {
    _setLoading(true);
    _setError(null);

    try {
      final response = await _apiService.checkRegistrationStatus(phoneNumber);
      final status = response['status'];
      
      switch (status) {
        case 'pending_otp_verification':
          return RegistrationStatus.pendingOtpVerification;
        case 'incomplete':
          return RegistrationStatus.incomplete;
        case 'registered':
          return RegistrationStatus.registered;
        default:
          return RegistrationStatus.notFound;
      }
    } catch (e) {
      _setError(e.toString());
      return RegistrationStatus.notFound;
    } finally {
      _setLoading(false);
    }
  }

  // Sign-up Stage 1
  Future<bool> signUpStage1({
    required String phoneNumber,
    required String password,
    required bool termsAccepted,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      await _apiService.signUpStage1(
        phoneNumber: phoneNumber,
        password: password,
        termsAccepted: termsAccepted,
      );

      // Save data locally
      await updateField('phone_number', phoneNumber);
      await updateField('password', password);
      await updateField('terms_accepted', termsAccepted);

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Verify OTP
  Future<bool> verifyOtp({
    required String phoneNumber,
    required String otp,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      final response = await _apiService.verifyOtp(
        phoneNumber: phoneNumber,
        otp: otp,
      );

      // Save unique registration code
      final uniqueCode = response['unique_registration_code'];
      if (uniqueCode != null) {
        await _storageService.saveUniqueRegistrationCode(uniqueCode);
        await _storageService.saveLastStageCompleted('stage_1');
        
        _registrationData = _registrationData.copyWith(
          uniqueRegistrationCode: uniqueCode,
          lastStageCompleted: 'stage_1',
        );
        notifyListeners();
      }

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Resend OTP
  Future<bool> resendOtp(String phoneNumber) async {
    _setLoading(true);
    _setError(null);

    try {
      await _apiService.resendOtp(phoneNumber);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Sign-up Stage 2
  Future<bool> signUpStage2({
    required String fullName,
    required DateTime dateOfBirth,
    required String address,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      final uniqueCode = await _storageService.getUniqueRegistrationCode();
      if (uniqueCode == null) {
        throw Exception('No registration code found');
      }

      await _apiService.signUpStage2(
        uniqueRegistrationCode: uniqueCode,
        fullName: fullName,
        dateOfBirth: dateOfBirth,
        address: address,
      );

      // Save data locally
      await updateField('full_name', fullName);
      await updateField('date_of_birth', dateOfBirth);
      await updateField('address', address);
      await _storageService.saveLastStageCompleted('stage_2');

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Sign-up Stage 3
  Future<bool> signUpStage3({
    required String documentType,
    required String documentImagePath,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      final uniqueCode = await _storageService.getUniqueRegistrationCode();
      if (uniqueCode == null) {
        throw Exception('No registration code found');
      }

      await _apiService.signUpStage3(
        uniqueRegistrationCode: uniqueCode,
        documentType: documentType,
        documentImage: File(documentImagePath),
      );

      // Save data locally and mark as completed
      await updateField('document_type', documentType);
      await updateField('document_image_path', documentImagePath);
      await _storageService.saveLastStageCompleted('stage_3');

      // Clear registration data as process is complete
      await _storageService.clearRegistrationData();

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Sign in
  Future<Map<String, dynamic>?> signIn({
    required String phoneNumber,
    required String password,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      final response = await _apiService.signIn(
        phoneNumber: phoneNumber,
        password: password,
      );

      // Save auth token if provided
      if (response['token'] != null) {
        await _storageService.saveAuthToken(response['token']);
      }

      return response;
    } catch (e) {
      _setError(e.toString());
      return null;
    } finally {
      _setLoading(false);
    }
  }

  // Get registration data for continuation
  Future<bool> loadExistingRegistration(String uniqueCode) async {
    _setLoading(true);
    _setError(null);

    try {
      final response = await _apiService.getRegistrationData(uniqueCode);
      
      // Update local data with server data
      if (response['phone_number'] != null) {
        await updateField('phone_number', response['phone_number']);
      }
      if (response['full_name'] != null) {
        await updateField('full_name', response['full_name']);
      }
      if (response['date_of_birth'] != null) {
        await updateField('date_of_birth', DateTime.parse(response['date_of_birth']));
      }
      if (response['address'] != null) {
        await updateField('address', response['address']);
      }
      if (response['document_type'] != null) {
        await updateField('document_type', response['document_type']);
      }

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Check for incomplete registration
  Future<bool> hasIncompleteRegistration() async {
    return await _storageService.hasIncompleteRegistration();
  }

  // Clear error
  void clearError() {
    _setError(null);
  }

  // Clear all data
  Future<void> clearAllData() async {
    await _storageService.clearAllData();
    _registrationData = RegistrationData();
    notifyListeners();
  }
}
