import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/pages/auth/otp_verification_page.dart';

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
        general_utils.showSnackbar(
          context,
          'Failed to continue registration: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
  }

  void _navigateToStage(String stage) {
    switch (stage) {
      case 'otp_verification':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OtpVerificationPage(
              phoneNumber: _registrationService.getPhoneNumber() ?? '',
            ),
          ),
        );
        break;
      case 'personal_details':
        Navigator.of(context).pushNamed('/registration/personal-details');
        break;
      case 'kyc':
        Navigator.of(context).pushNamed('/registration/kyc');
        break;
    }
  }

  String? _validatePhoneNumber(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your phone number';
    }
    // Basic phone number validation
    if (!RegExp(r'^\+?[\d\s\-\(\)]+$').hasMatch(value)) {
      return 'Please enter a valid phone number';
    }
    if (value.replaceAll(RegExp(r'[\s\-\(\)]'), '').length < 10) {
      return 'Phone number must be at least 10 digits';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    if (!RegExp(r'^(?=.*[a-zA-Z])(?=.*\d)').hasMatch(value)) {
      return 'Password must contain both letters and numbers';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (!_termsAccepted) {
      general_utils.showSnackbar(
        context,
        'Please accept the terms and conditions',
        general_utils.SnackBarType.warning,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check registration status first
      final status = await _registrationService.checkRegistrationStatus(_phoneController.text.trim());
      
      if (status == 'registered') {
        general_utils.showSnackbar(
          context,
          'Phone number already registered. Please sign in.',
          general_utils.SnackBarType.warning,
        );
        return;
      }

      if (status == 'pending_otp_verification') {
        _showContinueOtpDialog();
        return;
      }

      if (status == 'incomplete') {
        _showContinueIncompleteDialog();
        return;
      }

      // Proceed with new registration
      final success = await _registrationService.registerStage1(
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
        termsAccepted: _termsAccepted,
      );

      if (success && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OtpVerificationPage(
              phoneNumber: _phoneController.text.trim(),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Registration failed: $e',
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

  void _showContinueOtpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verification Pending'),
        content: const Text('This phone number is awaiting verification. Continue with existing verification or start new?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // Start new registration (this will override existing)
              _registerNew();
            },
            child: const Text('Start New'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => OtpVerificationPage(
                    phoneNumber: _phoneController.text.trim(),
                  ),
                ),
              );
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  void _showContinueIncompleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Incomplete Application'),
        content: const Text('An incomplete application exists for this phone number. Continue from where you left off or start fresh?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _registerNew();
            },
            child: const Text('Start New'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                final success = await _registrationService.continueExistingRegistration(_phoneController.text.trim());
                if (success) {
                  final nextStage = await _registrationService.getNextStage();
                  _navigateToStage(nextStage);
                }
              } catch (e) {
                if (mounted) {
                  general_utils.showSnackbar(
                    context,
                    'Failed to continue: $e',
                    general_utils.SnackBarType.error,
                  );
                }
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> _registerNew() async {
    try {
      final success = await _registrationService.registerStage1(
        phoneNumber: _phoneController.text.trim(),
        password: _passwordController.text,
        termsAccepted: _termsAccepted,
      );

      if (success && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OtpVerificationPage(
              phoneNumber: _phoneController.text.trim(),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Registration failed: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Registration'),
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
                  Icons.delivery_dining,
                  size: 80,
                  color: Colors.blue,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Join as a Driver',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Create your driver account',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Phone Number Field
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                    helperText: 'Enter your phone number including country code',
                  ),
                  keyboardType: TextInputType.phone,
                  validator: _validatePhoneNumber,
                ),
                const SizedBox(height: 16),

                // Password Field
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
                    helperText: 'At least 6 characters with letters and numbers',
                  ),
                  obscureText: !_isPasswordVisible,
                  validator: _validatePassword,
                ),
                const SizedBox(height: 16),

                // Confirm Password Field
                TextFormField(
                  controller: _confirmPasswordController,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isConfirmPasswordVisible ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                        });
                      },
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  obscureText: !_isConfirmPasswordVisible,
                  validator: _validateConfirmPassword,
                ),
                const SizedBox(height: 24),

                // Terms and Conditions
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _termsAccepted,
                      onChanged: (value) {
                        setState(() {
                          _termsAccepted = value ?? false;
                        });
                      },
                    ),
                    const Expanded(
                      child: Text(
                        'I agree to the Terms & Conditions and Privacy Policy',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Register Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _register,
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
                          'Create Account',
                          style: TextStyle(fontSize: 16),
                        ),
                ),
                const SizedBox(height: 24),

                // Back to login
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? '),
                    TextButton(
                      onPressed: widget.onTap,
                      child: const Text('Sign In'),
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
}