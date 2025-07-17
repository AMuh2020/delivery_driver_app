import 'package:delivery_driver_app/auth/login_or_register.dart';
import 'package:delivery_driver_app/services/location_service.dart';
import 'package:delivery_driver_app/services/location_service.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:delivery_driver_app/firebase_options.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the SharedPreferences service once
  await SharedPreferencesService().init();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await FcmMessageService().initialize();

  // get location permission
  await LocationService().handleLocationPermission();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: LoginOrRegister(),
    );
  }
}
