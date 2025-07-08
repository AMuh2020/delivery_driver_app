import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'shared_preferences_service.dart';

// It must be a top-level function (e.g. not a class method)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // If you're going to use other Firebase services in the background, such as Firestore,
  // make sure you call `initializeApp` before using other Firebase services.
  // await Firebase.initializeApp();

  print("Handling a background message: ${message.messageId}");
  // Handle the background message
  FcmMessageService().handleMessage(message, isBackground: true);
}

class FcmMessageService {
  // Use a private static instance to follow the Singleton pattern
  static final FcmMessageService _instance = FcmMessageService._internal();

  // A private constructor to prevent direct instantiation
  FcmMessageService._internal();

  // A factory constructor to return the singleton instance
  factory FcmMessageService() {
    return _instance;
  }

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final StreamController<RemoteMessage> _messageStreamController =
      StreamController.broadcast();

  Stream<RemoteMessage> get messageStream => _messageStreamController.stream;

  String _fcmToken = '';

  String get fcmToken => _fcmToken;

  // initialize the FCM message service
  Future<void> initialize() async {
    // Request permission for notifications
    await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Get the FCM token
    String? token = await _firebaseMessaging.getToken();
    if (token != null) {
      _fcmToken = token;
      debugPrint('FCM Token: $token');
      // Store the token in shared preferences or your backend
      await storeFCMToken(token);
    } else {
      debugPrint('Failed to get FCM token');
    }

    // Listen for token refreshes
    _firebaseMessaging.onTokenRefresh.listen((String newToken) async {
      debugPrint('FCM Token refreshed: $newToken');
      _fcmToken = newToken;
      await storeFCMToken(newToken);
    });

    // Handle messages when the app is in the foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      handleMessage(message);
    });

    // Handle messages when the app is opened from a terminated state
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      handleMessage(message, isBackground: true);
    });

    // Handle messages when the app is in the background
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  void handleMessage(RemoteMessage message, {bool isBackground = false}) {
    print(
        'Handling a ${isBackground ? 'background' : 'foreground'} message: ${message.messageId}');
    print('Message data: ${message.data}');
    print('Message notification: ${message.notification?.title}');
    print('Message notification: ${message.notification?.body}');

    _messageStreamController.sink.add(message);
    // Here you can add your logic to handle the message,
    // e.g., show a notification, update the UI, navigate to a specific screen, etc.
  }

  Future<void> storeFCMToken(String token) async {
    try {
      await SharedPreferencesService().setString('fcm_token', token);
      debugPrint('FCM token stored successfully.');
    } catch (e) {
      debugPrint('Error storing FCM token: $e');
    }
  }

  void dispose() {
    _messageStreamController.close();
  }
}