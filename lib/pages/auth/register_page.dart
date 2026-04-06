import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/utils/app_theme.dart';

class RegisterPage extends StatefulWidget {
  final VoidCallback? onTap;
  const RegisterPage({
    super.key,
    this.onTap
  });

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _registrationService = DriverRegistrationService();
  
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _termsAccepted = false;

  @override
  void initState() {
    super.initState();
    _checkExistingRegistration();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingRegistration() async {
    final hasIncomplete = await _registrationService.hasIncompleteRegistration();
    if (hasIncomplete && mounted) {
      _showContinueRegistrationDialog();
    }
  }

  void _showContinueRegistrationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Incomplete Registration'),
        content: const Text('You have an incomplete registration. Would you like to continue from where you left off?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _registrationService.clearRegistrationData();
            },
            child: const Text('Start New'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _continueExistingRegistration();
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> _continueExistingRegistration() async {
    try {
      final nextStage = await _registrationService.getNextStage();
      _navigateToStage(nextStage);
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(context, 'Failed to continue: $e', general_utils.SnackBarType.error);
      }
    }
  }

  void _navigateToStage(String stage) {
    switch (stage) {
      case 'otp_verification':
        context.push('/auth/otp', extra: _registrationService.getPhoneNumber());
        break;
      case 'personal_details':
        context.push('/auth/personal-details');
        break;
      case 'kyc':
        context.push('/auth/kyc');
        break;
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_termsAccepted) {
      general_utils.showSnackbar(context, 'Please accept the terms', general_utils.SnackBarType.warning);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final status = await _registrationService.checkRegistrationStatus(_phoneController.text.trim());
      
      if (status == 'registered') {
        general_utils.showSnackbar(context, 'Phone already registered. Please sign in.', general_utils.SnackBarType.warning);
        return;
      }

      final success = await _registrationService.registerStage1(
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
        termsAccepted: _termsAccepted,
      );

      if (success && mounted) {
        context.push('/auth/otp', extra: _phoneController.text.trim());
      }
    } catch (e) {
      if (mounted) general_utils.showSnackbar(context, 'Registration failed: $e', general_utils.SnackBarType.error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 40),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(Icons.person_add_rounded, size: 60, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Join the Fleet', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                const Text('Start earning as a Gbewa Driver', style: TextStyle(fontSize: 16, color: AppColors.textMedLight), textAlign: TextAlign.center),
                const SizedBox(height: 40),
                
                _buildTextField(
                  controller: _phoneController,
                  label: 'Phone Number',
                  icon: Icons.phone_android_rounded,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 20),
                _buildTextField(
                  controller: _passwordController,
                  label: 'Password',
                  icon: Icons.lock_outline_rounded,
                  isPassword: true,
                  isPasswordVisible: _isPasswordVisible,
                  onToggleVisibility: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                ),
                const SizedBox(height: 20),
                _buildTextField(
                  controller: _confirmPasswordController,
                  label: 'Confirm Password',
                  icon: Icons.lock_outline_rounded,
                  isPassword: true,
                  isPasswordVisible: _isConfirmPasswordVisible,
                  onToggleVisibility: () => setState(() => _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
                ),
                const SizedBox(height: 24),
                
                Row(
                  children: [
                    Checkbox(
                      value: _termsAccepted,
                      onChanged: (v) => setState(() => _termsAccepted = v ?? false),
                      activeColor: AppColors.primary,
                    ),
                    const Expanded(
                      child: Text('I agree to the Terms & Conditions', style: TextStyle(fontSize: 13, color: AppColors.textMedLight)),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                FilledButton(
                  onPressed: _isLoading ? null : _register,
                  child: _isLoading
                      ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Create Account'),
                ),
                
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already a member?', style: TextStyle(color: AppColors.textMedLight)),
                    TextButton(
                      onPressed: widget.onTap,
                      child: const Text('Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                    ),
                  ],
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
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? onToggleVisibility,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword && !isPasswordVisible,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.primary),
          suffixIcon: isPassword 
              ? IconButton(
                  icon: Icon(isPasswordVisible ? Icons.visibility : Icons.visibility_off, color: Colors.grey),
                  onPressed: onToggleVisibility,
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
        validator: (value) {
           if (value == null || value.isEmpty) return 'Field is required';
           return null;
        },
      ),
    );
  }
}