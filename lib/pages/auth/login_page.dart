import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/utils/app_theme.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onTap;
  const LoginPage({
    super.key,
    this.onTap,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _phoneNumberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final _authApiService = AuthApiService();
  final _registrationService = DriverRegistrationService();
  bool _isLoading = false;
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _phoneNumberController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_phoneNumberController.text.trim().isEmpty || 
        _passwordController.text.isEmpty) {
      general_utils.showSnackbar(
        context,
        'Please enter both phone number and password',
        general_utils.SnackBarType.warning,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _authApiService.login(false, credentials: {
        'identifier': _phoneNumberController.text.trim(),
        'password': _passwordController.text,
      });

      if (mounted) {
        final status = response['status'];
        
        switch (status) {
          case 'active':
            context.go('/home');
            break;
            
          case 'pending':
            _showStatusDialog(
              title: 'Account Under Review',
              message: 'Your driver application is currently being reviewed. You will receive an SMS notification once your account is activated.',
              showEditButton: false,
            );
            break;
            
          case 'rejected':
            final reason = response['reason'] ?? 'Your application was rejected. Please review and resubmit.';
            final uniqueCode = response['unique_registration_code'];
            _showStatusDialog(
              title: 'Application Rejected',
              message: reason,
              showEditButton: true,
              uniqueRegistrationCode: uniqueCode,
            );
            break;
            
          default:
            context.go('/home');
        }
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Login failed: ${e.toString().replaceFirst('Exception: ', '')}',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showStatusDialog({
    required String title,
    required String message,
    required bool showEditButton,
    String? uniqueRegistrationCode,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
          if (showEditButton)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _editApplication(uniqueRegistrationCode);
              },
              child: const Text('Edit Application'),
            ),
        ],
      ),
    );
  }

  Future<void> _editApplication(String? uniqueRegistrationCode) async {
    if (uniqueRegistrationCode == null) return;
    try {
      await _registrationService.getRegistrationData(uniqueRegistrationCode);
      if (mounted) context.push('/auth/kyc');
    } catch (e) {
      general_utils.showSnackbar(context, 'Failed to load application data', general_utils.SnackBarType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 60),
              // Premium Icon
              Center(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delivery_dining_rounded,
                    size: 80,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'Gbewa Driver',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const Text(
                'Sign in to continue your journey',
                style: TextStyle(fontSize: 16, color: AppColors.textMedLight),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              
              // Phone Field
              _buildTextField(
                controller: _phoneNumberController,
                label: 'Phone Number',
                icon: Icons.phone_android_rounded,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 20),
              
              // Password Field
              _buildTextField(
                controller: _passwordController,
                label: 'Password',
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                isPasswordVisible: _isPasswordVisible,
                onToggleVisibility: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
              ),
              
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {},
                  child: const Text('Forgot Password?', style: TextStyle(color: AppColors.primary)),
                ),
              ),
              const SizedBox(height: 32),
              
              // Login Button
              FilledButton(
                onPressed: _isLoading ? null : _login,
                child: _isLoading
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Sign In'),
              ),
              
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('New here?', style: TextStyle(color: AppColors.textMedLight)),
                  TextButton(
                    onPressed: widget.onTap,
                    child: const Text('Create Account', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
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
      ),
    );
  }
}