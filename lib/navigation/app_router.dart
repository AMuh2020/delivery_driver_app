import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/pages/main_shell.dart';
import 'package:delivery_driver_app/pages/home_page.dart';
import 'package:delivery_driver_app/pages/orders_page.dart';
import 'package:delivery_driver_app/pages/map_page.dart';
import 'package:delivery_driver_app/pages/settings_page.dart';
import 'package:delivery_driver_app/pages/auth/login_page.dart';
import 'package:delivery_driver_app/pages/auth/register_page.dart';
import 'package:delivery_driver_app/pages/auth/otp_verification_page.dart';
import 'package:delivery_driver_app/pages/auth/personal_details_page.dart';
import 'package:delivery_driver_app/pages/auth/kyc_page.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _homeNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _ordersNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _mapNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _settingsNavigatorKey = GlobalKey<NavigatorState>();

class AppRouter {
  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    redirect: (context, state) {
      final prefs = SharedPreferencesService();
      final token = prefs.getString('auth_token');
      final isLoggingIn = state.matchedLocation.startsWith('/auth');

      if (token == null && !isLoggingIn) {
        return '/auth/login';
      }

      if (token != null && isLoggingIn) {
        return '/home';
      }

      return null;
    },
    routes: [
      // Auth Routes
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => LoginPage(onTap: () => context.go('/auth/register')),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (context, state) => RegisterPage(onTap: () => context.go('/auth/login')),
      ),
      GoRoute(
        path: '/auth/otp',
        builder: (context, state) {
          final phone = state.extra as String? ?? '';
          return OtpVerificationPage(phoneNumber: phone);
        },
      ),
      GoRoute(
        path: '/auth/personal-details',
        builder: (context, state) => const PersonalDetailsPage(),
      ),
      GoRoute(
        path: '/auth/kyc',
        builder: (context, state) => const KycPage(),
      ),

      // Main Shell with Bottom Navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          // Home Branch
          StatefulShellBranch(
            navigatorKey: _homeNavigatorKey,
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          // Orders Branch
          StatefulShellBranch(
            navigatorKey: _ordersNavigatorKey,
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => const OrdersPage(),
              ),
            ],
          ),
          // Map Branch
          StatefulShellBranch(
            navigatorKey: _mapNavigatorKey,
            routes: [
              GoRoute(
                path: '/map',
                builder: (context, state) => const MapPage(),
              ),
            ],
          ),
          // Settings Branch
          StatefulShellBranch(
            navigatorKey: _settingsNavigatorKey,
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
