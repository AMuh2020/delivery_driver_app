import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:delivery_driver_app/firebase_options.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// Services
import 'package:delivery_driver_app/services/location_service.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/background_service.dart';

import 'package:delivery_driver_app/providers/auth_provider.dart';

// Navigation & Theme
import 'package:delivery_driver_app/navigation/app_router.dart';
import 'package:delivery_driver_app/utils/app_theme.dart';

// Controllers
import 'package:delivery_driver_app/controllers/home_controller.dart';
import 'package:delivery_driver_app/controllers/orders_controller.dart';
import 'package:delivery_driver_app/controllers/map_controller.dart';
import 'package:delivery_driver_app/controllers/settings_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Core Services
  await SharedPreferencesService().init();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  await FcmMessageService().initialize();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  // Inside an async function
  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();

  // Get location permission
  await LocationService().handleLocationPermission();

  // Initialize persistent background service
  await initializeService();

  // Visual polish
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => HomeController()),
        ChangeNotifierProvider(create: (_) => OrdersController()),
        ChangeNotifierProvider(create: (_) => MapController()),
        ChangeNotifierProvider(create: (_) => SettingsController()),
      ],
      child: const MainApp(),
    ),
  );
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Gbewa Driver',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: AppRouter.router,
    );
  }
}
