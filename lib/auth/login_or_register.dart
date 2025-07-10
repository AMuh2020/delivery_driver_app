import 'dart:async';
import 'dart:io';

import 'package:delivery_driver_app/pages/main_page.dart';
import 'package:delivery_driver_app/pages/auth/login_page.dart';
import 'package:delivery_driver_app/pages/auth/register_page.dart';
import 'package:delivery_driver_app/services/auth_api_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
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

  @override
  void initState() {
    super.initState();
    if (_sharedPreferencesService.getString('auth_token') != null) {
      _checkLogin();
    } else {
      setState(() {
        isLoggedIn = false;
      });
    }
  }

  Future<void> _checkLogin() async {
    try {
      await _authApiService.checkLoginWithToken();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) =>  const MainPage()),
        (Route<dynamic> route) => false,
      );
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
