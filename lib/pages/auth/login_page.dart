import 'package:delivery_driver_app/pages/main_page.dart';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/pages/auth/kyc_page.dart';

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
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _phoneNumberController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validatePhoneNumber(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your phone number';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }
    return null;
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

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _authApiService.login(
        _phoneNumberController.text.trim(),
        _passwordController.text,
      );

      if (mounted) {
        // Check if response contains driver status information
        final status = response['status'];
        
        switch (status) {
          case 'active':
            // Successful login with active account
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const MainPage(),
              ),
            );
            break;
            
          case 'pending':
            // Account is under review
            _showStatusDialog(
              title: 'Account Under Review',
              message: 'Your driver application is currently being reviewed. You will receive an SMS notification once your account is activated.',
              showEditButton: false,
            );
            break;
            
          case 'rejected':
            // Account was rejected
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
            // Regular successful login
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const MainPage(),
              ),
            );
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
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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
    if (uniqueRegistrationCode == null) {
      general_utils.showSnackbar(
        context,
        'Unable to edit application - no registration code found',
        general_utils.SnackBarType.error,
      );
      return;
    }

    try {
      // Load existing registration data
      await _registrationService.getRegistrationData(uniqueRegistrationCode);
      
      // Navigate to the appropriate stage based on what's missing
      // For rejection, typically it's KYC that needs editing
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => const KycPage(),
        ),
      );
    } catch (e) {
      general_utils.showSnackbar(
        context,
        'Failed to load application data: $e',
        general_utils.SnackBarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Sign In'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              
              // Logo/App Title
              const Icon(
                Icons.delivery_dining,
                size: 80,
                color: Colors.blue,
              ),
              const SizedBox(height: 16),
              const Text(
                'Delivery Driver',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Sign in to your driver account',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // Phone number field
              TextFormField(
                controller: _phoneNumberController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: _validatePhoneNumber,
              ),
              const SizedBox(height: 16),

              // Password field
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() {
                        _isPasswordVisible = !_isPasswordVisible;
                      });
                    },
                  ),
                  border: const OutlineInputBorder(),
                ),
                obscureText: !_isPasswordVisible,
                validator: _validatePassword,
              ),
              const SizedBox(height: 24),

              // Sign in button
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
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
                        'Sign In',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
              const SizedBox(height: 24),

              // Sign up option
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Don\'t have an account? '),
                  TextButton(
                    onPressed: widget.onTap,
                    child: const Text('Register as Driver'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}