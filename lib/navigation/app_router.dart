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
import 'package:delivery_driver_app/pages/splash_page.dart';
import 'package:delivery_driver_app/providers/auth_provider.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _homeNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _ordersNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _mapNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _settingsNavigatorKey = GlobalKey<NavigatorState>();

class AppRouter {
  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: AuthProvider(),
    redirect: (context, state) {
      final authProvider = AuthProvider();
      final isLoggedIn = authProvider.isLoggedIn;
      final isInitializing = authProvider.isInitializing;
      
      final isSplash = state.matchedLocation == '/splash';
      final isAuth = state.matchedLocation.startsWith('/auth');

      debugPrint('Router Redirect: location=${state.matchedLocation}, isInitializing=$isInitializing, isLoggedIn=$isLoggedIn');

      // 1. While waiting for initial token check, stay on splash or go to splash
      if (isInitializing) {
        return isSplash ? null : '/splash';
      }

      // 2. If already on splash but initialized, move to next page
      if (isSplash) {
        return isLoggedIn ? '/home' : '/auth/login';
      }

      // 3. Not logged in -> force login
      if (!isLoggedIn && !isAuth) {
        return '/auth/login';
      }

      // 4. Logged in but on auth page -> go home
      if (isLoggedIn && isAuth) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashPage(),
      ),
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
