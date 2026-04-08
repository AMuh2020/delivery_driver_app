import 'dart:async';
import 'dart:ui';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:delivery_driver_app/services/ws/ws_manager.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';

const String notificationChannelId = 'delivery_driver_service';
const int notificationId = 888;

bool _isInitialized = false;

/// Configuration for the service. This is called from the MAIN isolate only.
Future<void> initializeService() async {
  if (_isInitialized) return;
  _isInitialized = true;
  
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    notificationChannelId,
    'Delivery Driver Background Service',
    description: 'This channel is used for persistent delivery driver status.',
    importance: Importance.low,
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
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: notificationChannelId,
      initialNotificationTitle: 'Delivery Driver',
      initialNotificationContent: 'Initializing...',
      foregroundServiceNotificationId: notificationId,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: (service) {},
      onBackground: (service) => false,
    ),
  );
}

/// ENTRY POINT for the background isolate.
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  // Register plugins for background isolate
  DartPluginRegistrant.ensureInitialized();
  
  try {
    // Initialize notification plugin
    final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();
    
    // Using a more robust icon resolving strategy
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('ic_launcher'); // We copied this to drawable/ic_launcher.png
    
    await plugin.initialize(
        settings: const InitializationSettings(android: initializationSettingsAndroid),
        onDidReceiveNotificationResponse: (details) {
          // Handle notification tap in background if needed
        }
    );

    if (service is AndroidServiceInstance) {
      service.on('setAsForeground').listen((event) {
        service.setAsForegroundService();
      });

      service.on('setAsBackground').listen((event) {
        service.setAsBackgroundService();
      });

      await plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(const AndroidNotificationChannel(
        'foreground_service_channel', // id
        'Foreground Service',        // name
        description: 'Keep the app running in the background',
        importance: Importance.low,
      ));
      
      plugin.show(
        id: 888, // Constant ID for the persistent notification
        title: 'Delivery Service Active',
        body: 'Watching for new orders...',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'foreground_service_channel',
            'Foreground Service',
            ongoing: true,
            importance: Importance.low, // Use low for persistent, high for alerts
            priority: Priority.low,
            icon: 'ic_launcher', // Must exist in drawable folder
          ),
        ),
      );
      service.setAsForegroundService();
    }
    

    // Initialize WsManager
    final WsManager manager = WsManager(service);
    await manager.init();
    
    print('[BG_SERVICE] WsManager ready in background isolate');

    // Initial notification update (since stream listeners won't fire until a state change)
    _updateNotification(service, plugin, manager);

    // Notification update logic
    manager.stateStream.listen((_) => _updateNotification(service, plugin, manager));
    manager.driverStatusStream.listen((_) => _updateNotification(service, plugin, manager));
    manager.assignmentStream.listen((assignment) {
      _updateNotification(service, plugin, manager);
      if (assignment != null) {
        _showAssignmentNotification(plugin, assignment.orderId);
      }
    });

    // Lifecycle signals
    service.on('stopService').listen((_) async {
      print('[BG_SERVICE] Stopping background service');
      manager.disconnect();
      await service.stopSelf();
    });

  } catch (e, stack) {
    print('[BG_SERVICE] FATAL STARTUP ERROR: $e');
    print('[BG_SERVICE] STACK: $stack');
  }
}

void _updateNotification(
  ServiceInstance service,
  FlutterLocalNotificationsPlugin plugin,
  WsManager manager,
) {
  try {
    String content = 'Offline';
    final state = manager.currentState;
    final status = manager.driverStatus;
    final assignment = manager.currentAssignment;

    if (state == WebSocketState.connected) {
      if (status == DriverStatus.onAssignment) {
        content = 'Active Order: ${assignment?.orderId}';
      } else if (status == DriverStatus.available) {
        content = 'Online - Ready for orders';
      }
    } else if (state == WebSocketState.connecting || state == WebSocketState.reconnecting) {
      content = 'Connecting...';
    }

    if (service is AndroidServiceInstance) {
      if (state == WebSocketState.connected) {
        service.setForegroundNotificationInfo(
          title: 'Gbewa Driver',
          content: content,
        );
      } else {
        service.setForegroundNotificationInfo(
          title: 'Gbewa Driver',
          content: 'Offline - ${content}',
        );
      }
    }
  } catch (e) {
    print('[BG_SERVICE] Notification update failed: $e');
  }
}

Future<void> _showAssignmentNotification(
  FlutterLocalNotificationsPlugin plugin,
  String orderId,
) async {
  try {
    await plugin.show(
      id: 999, // Separate ID from 888 to avoid collisions
      title: 'New Assignment',
      body: 'Order #$orderId has been assigned',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'high_priority_assignments',
          'Order Alerts',
          importance: Importance.max,
          priority: Priority.high,
          fullScreenIntent: true,
          icon: 'ic_launcher',
          ticker: 'New Order Assignment',
        ),
      ),
    );
  } catch (e) {
    print('[BG_SERVICE] Assignment notification failed: $e');
  }
}
