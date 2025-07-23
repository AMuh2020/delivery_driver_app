import 'dart:async';

import 'package:delivery_driver_app/pages/main_page.dart';
import 'package:delivery_driver_app/pages/auth/login_page.dart';
import 'package:delivery_driver_app/pages/auth/register_page.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/pages/auth/otp_verification_page.dart';
import 'package:delivery_driver_app/pages/auth/personal_details_page.dart';
import 'package:delivery_driver_app/pages/auth/kyc_page.dart';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;


class LoginOrRegister extends StatefulWidget {
  const LoginOrRegister({super.key});

  @override
  State<LoginOrRegister> createState() => _LoginOrRegisterState();
}

class _LoginOrRegisterState extends State<LoginOrRegister> {
  bool isLoggedIn = true;
  bool showLoginPage = true;
  final AuthApiService _authApiService = AuthApiService();
  final SharedPreferencesService _sharedPreferencesService = SharedPreferencesService();
  final DriverRegistrationService _registrationService = DriverRegistrationService();

  @override
  void initState() {
    super.initState();
    if (_sharedPreferencesService.getString('auth_token') != null) {
      _checkLogin();
    } else {
      _checkIncompleteRegistration();
    }
  }

  Future<void> _checkIncompleteRegistration() async {
    final hasIncomplete = await _registrationService.hasIncompleteRegistration();
    if (hasIncomplete) {
      _showContinueRegistrationDialog();
    } else {
      setState(() {
        isLoggedIn = false;
      });
    }
  }

  void _showContinueRegistrationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Incomplete Registration'),
        content: const Text('You have an incomplete driver registration. Would you like to continue from where you left off?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _registrationService.clearRegistrationData();
              setState(() {
                isLoggedIn = false;
              });
            },
            child: const Text('Start New'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await _continueExistingRegistration();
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
      setState(() {
        isLoggedIn = false;
      });
    }
  }

  void _navigateToStage(String stage) {
    switch (stage) {
      case 'otp_verification':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => OtpVerificationPage(
              phoneNumber: _registrationService.getPhoneNumber() ?? '',
            ),
          ),
        );
        break;
      case 'personal_details':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const PersonalDetailsPage(),
          ),
        );
        break;
      case 'kyc':
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const KycPage(),
          ),
        );
        break;
      default:
        setState(() {
          isLoggedIn = false;
        });
    }
  }

  Future<void> _checkLogin() async {
    try {
      await _authApiService.checkLoginWithToken();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) =>  const MainPage()),
          (Route<dynamic> route) => false,
        );
      }
      return;
    } on AuthException catch (e) {
      general_utils.showSnackbar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        general_utils.SnackBarType.error,
      );
    } catch (e) {
      print('Error checking login: $e');
    }
    setState(() {
      isLoggedIn = false;
    });
  }

  // toggle between login and register pages
  void togglePage() {
    setState(() {
      showLoginPage = !showLoginPage;
    });
  }


  @override
  Widget build(BuildContext context) {
    // checks if a user is loggedin
    if (isLoggedIn) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    } else {
      if (showLoginPage) {
        return LoginPage(onTap: togglePage);
      } else {
        return RegisterPage(onTap: togglePage);
      }
    }
  }
}
