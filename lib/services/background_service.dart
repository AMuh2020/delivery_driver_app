import 'dart:async';
import 'dart:ui';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'ws_service.dart';
import 'shared_preferences_service.dart';

const String notificationChannelId = 'delivery_driver_service';
const int notificationId = 888;

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    notificationChannelId,
    'Delivery Driver Background Service',
    description: 'This channel is used for persistent delivery driver status.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
      notificationChannelId: notificationChannelId,
      initialNotificationTitle: 'Delivery Driver',
      initialNotificationContent: 'Connecting...',
      foregroundServiceNotificationId: notificationId,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: (service) {},
      onBackground: (service) => false,
    ),
  );
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // Initialize WebSocket Service in the background isolate
  final WsService wsService = WsService();
  final SharedPreferencesService prefs = SharedPreferencesService();
  
  // Listen for state changes to update notification
  wsService.stateStream.listen((state) {
    _updateNotification(service, flutterLocalNotificationsPlugin, wsService);
  });

  wsService.driverStatusStream.listen((status) {
    _updateNotification(service, flutterLocalNotificationsPlugin, wsService);
  });

  wsService.assignmentStream.listen((assignment) {
    _updateNotification(service, flutterLocalNotificationsPlugin, wsService);
    if (assignment != null) {
      // Trigger a heads-up notification for new assignment
      _showAssignmentNotification(flutterLocalNotificationsPlugin, assignment.orderId);
    }
  });

  // Listen for stop signal
  service.on('stopService').listen((event) {
    wsService.disconnect();
    service.stopSelf();
  });

  // Listen for start signal
  service.on('startService').listen((event) async {
    print('[BG_SERVICE] Start signal received');
    await wsService.connect();
  });

  // Listen for commands from foreground
  service.on('acceptOrder').listen((event) {
    if (event != null) {
      wsService.acceptOrder(event['orderId']);
    }
  });

  service.on('rejectOrder').listen((event) {
    if (event != null) {
      wsService.rejectOrder(event['orderId'], reason: event['reason']);
    }
  });

  service.on('confirmOrderPickup').listen((event) {
    if (event != null) {
      wsService.confirmOrderPickup(event['orderId']);
    }
  });

  service.on('completeDelivery').listen((event) {
    if (event != null) {
      wsService.completeDelivery(event['orderId'], event['confirmationCode']);
    }
  });

  // Check if we should auto-connect (e.g. if driver was online before app close)
  await prefs.init(); // Ensure prefs are initialized
  wsService.setIsBackground(true); // Critical: set as background instance
  final String? userId = prefs.getString('user_id');
  final String? authToken = prefs.getString('auth_token');
  
  if (userId != null && authToken != null) {
    print('[BG_SERVICE] Attempting background auto-connect');
    await wsService.connect();
  }
}

Future<void> _updateNotification(
  ServiceInstance service,
  FlutterLocalNotificationsPlugin plugin,
  WsService wsService,
) async {
  String title = 'Delivery Driver';
  String content = 'Offline';

  if (wsService.isConnected) {
    if (wsService.isOnAssignment) {
      final phase = wsService.currentAssignment?.phase;
      content = 'On Assignment: ${phase.toString().split('.').last}';
    } else if (wsService.isAvailable) {
      content = 'Online - Ready for orders';
    }
  } else if (wsService.isConnecting || wsService.isReconnecting) {
    content = 'Connecting...';
  }

  if (service is AndroidServiceInstance) {
    if (await service.isForegroundService()) {
      plugin.show(
        notificationId,
        title,
        content,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            notificationChannelId,
            'Delivery Driver Background Service',
            icon: '@mipmap/ic_launcher', // Use default icon
            ongoing: true,
          ),
        ),
      );
    }
  }
}

Future<void> _showAssignmentNotification(
  FlutterLocalNotificationsPlugin plugin,
  String orderId,
) async {
  await plugin.show(
    999,
    'New Order Assignment',
    'Order #$orderId has been assigned to you!',
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'high_priority_assignments',
        'Order Assignments',
        importance: Importance.max,
        priority: Priority.high,
        fullScreenIntent: true,
      ),
    ),
  );
}
