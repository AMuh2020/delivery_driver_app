import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/utils/app_theme.dart';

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
    final existingName = _registrationService.getFullName();
    final existingAddress = _registrationService.getAddress();
    final existingDob = _registrationService.getDateOfBirth();
    
    if (existingName != null) _fullNameController.text = existingName;
    if (existingAddress != null) _addressController.text = existingAddress;
    if (existingDob != null) _selectedDateOfBirth = existingDob;
  }

  Future<void> _selectDateOfBirth() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateOfBirth ?? DateTime(2000),
      firstDate: DateTime(1940),
      lastDate: DateTime.now().subtract(const Duration(days: 6570)),
    );
    
    if (picked != null) setState(() => _selectedDateOfBirth = picked);
  }

  Future<void> _savePersonalDetails() async {
    if (!_formKey.currentState!.validate() || _selectedDateOfBirth == null) return;

    setState(() => _isLoading = true);

    try {
      final success = await _registrationService.registerStage2(
        fullName: _fullNameController.text.trim(),
        dateOfBirth: _selectedDateOfBirth!,
        address: _addressController.text.trim(),
      );

      if (success && mounted) {
        context.pushReplacement('/auth/kyc');
      }
    } catch (e) {
      if (mounted) general_utils.showSnackbar(context, 'Failed to save details: $e', general_utils.SnackBarType.error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Info')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.person_outline_rounded, size: 60, color: AppColors.primary),
                ),
                const SizedBox(height: 32),
                const Text('Tell us about you', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Help us verify your identity', style: TextStyle(color: AppColors.textMedLight)),
                const SizedBox(height: 48),
                
                _buildTextField(
                  controller: _fullNameController,
                  label: 'Full Name',
                  icon: Icons.badge_outlined,
                ),
                const SizedBox(height: 20),
                
                GestureDetector(
                  onTap: _selectDateOfBirth,
                  child: _buildTextField(
                    controller: TextEditingController(
                      text: _selectedDateOfBirth == null ? '' : DateFormat('MMMM dd, yyyy').format(_selectedDateOfBirth!)
                    ),
                    label: 'Date of Birth',
                    icon: Icons.cake_outlined,
                    enabled: false,
                  ),
                ),
                const SizedBox(height: 20),
                
                _buildTextField(
                  controller: _addressController,
                  label: 'Residential Address',
                  icon: Icons.home_work_outlined,
                  maxLines: 3,
                ),
                const SizedBox(height: 40),
                
                FilledButton(
                  onPressed: _isLoading ? null : _savePersonalDetails,
                  child: _isLoading 
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    bool enabled = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.primary),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
      ),
    );
  }
}
