import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/pages/auth/kyc_page.dart';

class PersonalDetailsPage extends StatefulWidget {
  const PersonalDetailsPage({super.key});

  @override
  State<PersonalDetailsPage> createState() => _PersonalDetailsPageState();
}

class _PersonalDetailsPageState extends State<PersonalDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _registrationService = DriverRegistrationService();
  
  DateTime? _selectedDateOfBirth;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _loadExistingData() {
    // Load any existing data from storage
    final existingName = _registrationService.getFullName();
    final existingAddress = _registrationService.getAddress();
    final existingDob = _registrationService.getDateOfBirth();
    
    if (existingName != null) {
      _fullNameController.text = existingName;
    }
    if (existingAddress != null) {
      _addressController.text = existingAddress;
    }
    if (existingDob != null) {
      _selectedDateOfBirth = existingDob;
    }
  }

  String? _validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name';
    }
    if (value.trim().length < 2) {
      return 'Name must be at least 2 characters';
    }
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
      return 'Name can only contain letters and spaces';
    }
    return null;
  }

  String? _validateAddress(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your address';
    }
    if (value.trim().length < 10) {
      return 'Please enter a complete address';
    }
    return null;
  }

  String? _validateDateOfBirth() {
    if (_selectedDateOfBirth == null) {
      return 'Please select your date of birth';
    }
    
    final age = DateTime.now().difference(_selectedDateOfBirth!).inDays / 365;
    if (age < 18) {
      return 'You must be at least 18 years old';
    }
    if (age > 80) {
      return 'Please enter a valid date of birth';
    }
    
    return null;
  }

  Future<void> _selectDateOfBirth() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateOfBirth ?? DateTime(2000),
      firstDate: DateTime(1940),
      lastDate: DateTime.now().subtract(const Duration(days: 6570)), // 18 years ago
      helpText: 'Select Date of Birth',
      confirmText: 'Confirm',
      cancelText: 'Cancel',
    );
    
    if (picked != null && picked != _selectedDateOfBirth) {
      setState(() {
        _selectedDateOfBirth = picked;
      });
    }
  }

  Future<void> _savePersonalDetails() async {
    if (!_formKey.currentState!.validate()) return;
    
    final dobError = _validateDateOfBirth();
    if (dobError != null) {
      general_utils.showSnackbar(
        context,
        dobError,
        general_utils.SnackBarType.warning,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final success = await _registrationService.registerStage2(
        fullName: _fullNameController.text.trim(),
        dateOfBirth: _selectedDateOfBirth!,
        address: _addressController.text.trim(),
      );

      if (success && mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const KycPage(),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to save details: $e',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Personal Details'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                
                // Header
                const Icon(
                  Icons.person,
                  size: 80,
                  color: Colors.blue,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Personal Information',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please provide your personal details',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Full Name Field
                TextFormField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                    helperText: 'Enter your full name as it appears on your ID',
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: _validateFullName,
                ),
                const SizedBox(height: 16),

                // Date of Birth Field
                InkWell(
                  onTap: _selectDateOfBirth,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date of Birth',
                      prefixIcon: const Icon(Icons.calendar_today),
                      border: const OutlineInputBorder(),
                      helperText: 'You must be at least 18 years old',
                      errorText: _selectedDateOfBirth == null ? null : _validateDateOfBirth(),
                    ),
                    child: Text(
                      _selectedDateOfBirth == null
                          ? 'Select your date of birth'
                          : DateFormat('MMM dd, yyyy').format(_selectedDateOfBirth!),
                      style: TextStyle(
                        fontSize: 16,
                        color: _selectedDateOfBirth == null ? Colors.grey : Colors.black,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Address Field
                TextFormField(
                  controller: _addressController,
                  decoration: const InputDecoration(
                    labelText: 'Residential Address',
                    prefixIcon: Icon(Icons.location_on),
                    border: OutlineInputBorder(),
                    helperText: 'Enter your complete residential address',
                  ),
                  maxLines: 3,
                  textCapitalization: TextCapitalization.words,
                  validator: _validateAddress,
                ),
                const SizedBox(height: 32),

                // Continue Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _savePersonalDetails,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Continue',
                          style: TextStyle(fontSize: 16),
                        ),
                ),
                const SizedBox(height: 16),

                // Progress indicator
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    SizedBox(width: 4),
                    Text('Phone Verified', style: TextStyle(color: Colors.green, fontSize: 12)),
                    SizedBox(width: 16),
                    Icon(Icons.radio_button_checked, color: Colors.blue, size: 16),
                    SizedBox(width: 4),
                    Text('Personal Details', style: TextStyle(color: Colors.blue, fontSize: 12)),
                    SizedBox(width: 16),
                    Icon(Icons.radio_button_unchecked, color: Colors.grey, size: 16),
                    SizedBox(width: 4),
                    Text('Identity Verification', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
