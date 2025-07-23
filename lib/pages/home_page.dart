import 'package:delivery_driver_app/components/status_card.dart';
import 'package:delivery_driver_app/components/waiting_for_order.dart';
import 'package:delivery_driver_app/components/driver_header.dart';
import 'package:delivery_driver_app/components/online_toggle.dart';
import 'package:delivery_driver_app/components/current_delivery_section.dart';
import 'package:delivery_driver_app/components/active_order_card.dart'; // Updated for new AssignmentPhase enum
import 'package:delivery_driver_app/components/completion_code_dialog.dart';
import 'package:delivery_driver_app/components/debug_section.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:delivery_driver_app/services/order_handler.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;

class HomePage extends StatefulWidget {
  final WsService wsService; // Accept WebSocket service as parameter
  
  const HomePage({super.key, required this.wsService});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final WsService _wsService;
  final _prefs = SharedPreferencesService();
  final _fcmService = FcmMessageService();
  late final OrderHandler _orderHandler;
  
  bool _isOnline = false;
  bool _isLocationTracking = false;
  bool _isWebSocketConnected = false;
  WebSocketState _currentWebSocketState = WebSocketState.disconnected;
  // replace with a more structured order object
  Map<String, dynamic>? _currentOrderDetails; // Store current order details

  
  StreamSubscription? _fcmSubscription;
  StreamSubscription? _wsStateSubscription;
  StreamSubscription? _wsErrorSubscription;
  StreamSubscription? _wsOrderSubscription;
  StreamSubscription? _wsDriverStatusSubscription;

  @override
  void initState() {
    super.initState();
    _wsService = widget.wsService; // Use the passed WebSocket service
    
    // Initialize order handler
    _orderHandler = OrderHandler(
      context: context,
      wsService: _wsService,
      prefs: _prefs,
      onLocationTrackingStart: _startLocationTracking,
    );
    
    // Initialize online status based on current WebSocket state
    _isOnline = _wsService.isConnected;
    _isWebSocketConnected = _wsService.isConnected;
    _currentWebSocketState = _wsService.currentState;
    
    // Check if driver is on assignment (replaces old driver state checks)
    _isLocationTracking = _wsService.isOnAssignment;
    
    _initializeServices();
  }

  @override
  void dispose() {
    _orderHandler.dispose();
    _fcmSubscription?.cancel();
    _wsStateSubscription?.cancel();
    _wsErrorSubscription?.cancel();
    _wsOrderSubscription?.cancel();
    _wsDriverStatusSubscription?.cancel();
    // DO NOT call _wsService.forceDisconnect() here - let the parent handle it
    super.dispose();
  }

  Future<void> _initializeServices() async {
    // Initialize FCM service
    // await _fcmService.initialize();
    
    // Listen for FCM messages (for other notifications, not orders)
    _fcmSubscription = _fcmService.messageStream.listen((message) {
      _handleFCMMessage(message);
    });

    // Listen for WebSocket order assignment requests (replaces old orderStream)
    _wsOrderSubscription = _wsService.orderAssignmentStream.listen((assignmentData) {
      print('[HOME_PAGE] Order assignment request received: $assignmentData');
      
      // Convert assignment request to old Order format for compatibility
      try {
        final orderData = {
          'order_id': assignmentData['orderId'],
          'restaurant_name': assignmentData['vendorAddress'] ?? 'Restaurant',
          'pickup_address': assignmentData['vendorAddress'],
          'dropoff_address': assignmentData['customerAddress'],
          'delivery_fee': assignmentData['payout']?.toString() ?? '0',
          'customer_name': 'Customer',
          'special_instructions': assignmentData['orderDetails']?.toString() ?? '',
          'order_time': DateTime.now().toIso8601String(),
        };
        
        // Create Order object and show dialog
        final order = Order.fromJson(orderData);
        _orderHandler.showOrderNotification(order);
        
      } catch (e) {
        print('[HOME_PAGE] Error processing assignment request: $e');
      }
    });

    // Listen for WebSocket state changes
    _wsStateSubscription = _wsService.stateStream.listen((state) {
      setState(() {
        _currentWebSocketState = state;
        _isWebSocketConnected = state == WebSocketState.connected;
      });

      // once connected, request current order status
      if (state == WebSocketState.connected) {
        _restoreOrderState();
      }
      
      // Keep switch on during reconnection attempts
      if (state == WebSocketState.reconnecting && !_isOnline) {
        setState(() {
          _isOnline = true; // Keep switch on during reconnection
        });
      }
      
      // Turn off the online switch only when connection fails completely (not during reconnection)
      if (state == WebSocketState.failed || state == WebSocketState.disconnected) {
        setState(() {
          _isOnline = false;
        });
      }
      
      // Turn the switch back on when successfully connected
      if (state == WebSocketState.connected && !_isOnline) {
        setState(() {
          _isOnline = true;
        });
      }
    });
    
    // Listen for WebSocket connection errors
    _wsErrorSubscription = _wsService.errorStream.listen((errorMessage) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'WebSocket error: $errorMessage',
          general_utils.SnackBarType.error,
        );
      }
    });
    
    // Listen for driver status changes (replaces old driverStateStream)
    _wsDriverStatusSubscription = _wsService.driverStatusStream.listen((driverStatus) {
      setState(() {
        // Update location tracking based on driver status and assignment
        _isLocationTracking = _wsService.isOnAssignment;
      });
      
      // Show notifications for status changes
      if (_wsService.isOnAssignment) {
        _showDeliveryStartedNotification();
      } else if (driverStatus == DriverStatus.available) {
        _showDeliveryEndedNotification();
      }
      
      // Show specific notification when order becomes ready
      if (_wsService.currentAssignment?.phase == AssignmentPhase.readyForPickup) {
        if (mounted) {
          general_utils.showSnackbar(
            context,
            'Order is ready for pickup! You can now mark it as picked up.',
            general_utils.SnackBarType.success,
          );
        }
      }
    });

    // after all subscriptions are set up, restore the order state
    _restoreOrderState();
  }

  void _handleFCMMessage(RemoteMessage message) {
    try {
      // Handle non-order FCM messages (notifications, etc.)
      final messageData = message.data;
      final messageType = messageData['type'];
      
      switch (messageType) {
        case 'driver_notification':
          // Handle driver-specific notifications
          if (mounted) {
            general_utils.showSnackbar(
              context,
              messageData['message'] ?? 'New notification received',
              general_utils.SnackBarType.info,
            );
          }
          break;
          
        default:
          print('Unknown FCM message type: $messageType');
          break;
      }
    } catch (e) {
      print('Error parsing FCM message: $e');
    }
  }

  void _toggleOnlineStatus() async {
    // Prevent disconnecting during active delivery (use new assignment check)
    if (_isOnline && _wsService.isOnAssignment) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Cannot go offline during an active delivery',
          general_utils.SnackBarType.warning,
        );
      }
      return;
    }
    
    if (_isOnline) {
      // Going offline
      setState(() {
        _isOnline = false;
      });
      _wsService.disconnect();
      _stopLocationTracking();
    } else {
      // Going online - attempt to connect
      setState(() {
        _isOnline = true;
      });
      
      try {
        _wsService.connect();
        
        // Give it a moment to connect, then check if it failed
        // await Future.delayed(const Duration(milliseconds: 500));
        
        // Driver status is now managed automatically by the server
        // No need to manually set available status
        
      } catch (e) {
        // Connection failed immediately
        setState(() {
          _isOnline = false;
        });
        
        if (mounted) {
          general_utils.showSnackbar(
            context,
            'Failed to connect to server: $e',
            general_utils.SnackBarType.error,
          );
        }
      }
    }
  }

  void _startLocationTracking() {
    // This method is now only used for non-delivery location tracking
    // Actual delivery location tracking is handled by _startDeliveryMode
    setState(() {
      _isLocationTracking = true;
    });
    
    // Reload order details when starting location tracking
    _loadCurrentOrderDetails();
  }

  void _stopLocationTracking() async {
    setState(() {
      _isLocationTracking = false;
    });
    
    // Complete the delivery if there's an active order
    // final currentOrderId = _prefs.getInt('current_order_id');
    // if (currentOrderId != null) {
    //   _orderHandler.sendCompleteDelivery(currentOrderId.toString());
    // }
    
    setState(() {
      _isLocationTracking = false;
    });
  }

  void _showDeliveryStartedNotification() {
    if (mounted) {
      general_utils.showSnackbar(
        context,
        'Delivery started! Location tracking enabled.',
        general_utils.SnackBarType.success,
      );
    }
  }

  void _showDeliveryEndedNotification() {
    if (mounted) {
      general_utils.showSnackbar(
        context,
        'Delivery ended! Location tracking disabled.',
        general_utils.SnackBarType.info,
      );
    }
  }

  void _loadCurrentOrderDetails() {
    final orderDetails = _prefs.getJson('current_order_details');
    if (orderDetails != null) {
      setState(() {
        _currentOrderDetails = orderDetails;
      });
    }
  }

  Future<void> _restoreOrderState() async {
    print('[HOME_PAGE] Starting order state restoration...');
    try {
      // State restoration is now handled automatically by the WebSocket service
      // The server will send DRIVER_STATE_RESTORE message upon connection
      print('[HOME_PAGE] Order state restoration handled by WebSocket service');
      
      // Update UI based on current assignment if any
      final currentAssignment = _wsService.currentAssignment;
      if (currentAssignment != null) {
        setState(() {
          _isLocationTracking = true;
          _isOnline = true;
        });
        
        print('[HOME_PAGE] Current assignment restored: ${currentAssignment.orderId}');
        
        // Show notification about restored assignment
        if (mounted) {
          String phaseText = _getPhaseDisplayText(currentAssignment.phase);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Resumed $phaseText for order #${currentAssignment.orderId}'),
              backgroundColor: Colors.blue,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        // No ongoing assignment, just load any stored details for compatibility
        _loadCurrentOrderDetails();
      }
    } catch (e) {
      print('[HOME_PAGE] Error during state restoration: $e');
      // Fallback to loading order details
      _loadCurrentOrderDetails();
    }
  }

  /// Helper method to get display text for assignment phases
  String _getPhaseDisplayText(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'assigned order';
      case AssignmentPhase.enRoutePickup:
        return 'pickup phase';
      case AssignmentPhase.readyForPickup:
        return 'ready for pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'delivery phase';
      case AssignmentPhase.delivered:
        return 'delivered order';
    }
  }

  void _showCompletionCodeDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CompletionCodeDialog(
        onSuccess: _completeDeliveryWithCode,
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _completeDeliveryWithCode(String code) async {
    print('Completing delivery with code: $code');
    _orderHandler.sendCompleteDelivery(code);
    // _stopLocationTracking();
  }

  // Method now updated to work with new WebSocket service and AssignmentPhase
  void _markOrderAsPickedUp() async {
    try {
      // Use new WebSocket service method for pickup confirmation
      final currentAssignment = _wsService.currentAssignment;
      if (currentAssignment != null) {
        await _wsService.confirmOrderPickup(currentAssignment.orderId);
      }
      
      setState(() {
        // UI will be updated automatically via assignment stream
      });
      
      // Show confirmation
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as picked up! Now en route to delivery.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error marking order as picked up: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to mark order as picked up: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header section
              DriverHeader(isOnline: _isOnline),
              const SizedBox(height: 20),
              
              // Status cards
              StatusCard(
                currentWebSocketState: _currentWebSocketState,
                isLocationTracking: _isLocationTracking,
              ),
              const SizedBox(height: 20),
              
              // Online/Offline toggle
              OnlineToggle(
                isOnline: _isOnline,
                isWebSocketConnected: _isWebSocketConnected,
                wsService: _wsService,
                onToggle: _toggleOnlineStatus,
              ),
              const SizedBox(height: 20),
              
              // Current delivery section - Now using new AssignmentPhase enum
              if (_isOnline && _isLocationTracking && _currentOrderDetails != null && _wsService.currentAssignment != null)
                ActiveOrderCard(
                  order: Order.fromJson(_currentOrderDetails!),
                  assignmentPhase: _wsService.currentAssignment!.phase,
                  onCompleteDelivery: _showCompletionCodeDialog,
                  onMarkPickedUp: _markOrderAsPickedUp,
                ),
              
              // Fallback current delivery section (if no order details stored)
              if (_isOnline && _isLocationTracking && _currentOrderDetails == null)
                CurrentDeliverySection(
                  onCompleteDelivery: _showCompletionCodeDialog,
                ),
              
              // Order history or empty state
              if (_isOnline && !_isLocationTracking)
                const WaitingForOrder(),
              
              // Debug section (for development)
              if (!_isOnline)
                DebugSection(
                  onSimulateOrder: () => _orderHandler.simulateIncomingOrder(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
