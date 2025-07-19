import 'package:delivery_driver_app/components/status_card.dart';
import 'package:delivery_driver_app/components/waiting_for_order.dart';
import 'package:delivery_driver_app/components/driver_header.dart';
import 'package:delivery_driver_app/components/online_toggle.dart';
import 'package:delivery_driver_app/components/current_delivery_section.dart';
import 'package:delivery_driver_app/components/active_order_card.dart';
import 'package:delivery_driver_app/components/completion_code_dialog.dart';
import 'package:delivery_driver_app/components/debug_section.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:delivery_driver_app/services/order_handler.dart';
import 'package:delivery_driver_app/services/order_state_manager.dart';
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
  late final OrderStateManager _orderStateManager;
  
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
  StreamSubscription? _wsDriverStateSubscription;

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
    
    // Initialize order state manager
    _orderStateManager = OrderStateManager(
      prefs: _prefs,
      wsService: _wsService,
    );
    
    // Initialize online status based on current WebSocket state
    _isOnline = _wsService.isConnected;
    _isWebSocketConnected = _wsService.isConnected;
    _currentWebSocketState = _wsService.currentState;
    _isLocationTracking = _wsService.driverState == DriverState.enRoutePickup || 
                         _wsService.driverState == DriverState.orderReadyForPickup ||
                         _wsService.driverState == DriverState.enRouteDelivery;
    
    
    _initializeServices();
  }

  @override
  void dispose() {
    _orderHandler.dispose();
    _fcmSubscription?.cancel();
    _wsStateSubscription?.cancel();
    _wsErrorSubscription?.cancel();
    _wsOrderSubscription?.cancel();
    _wsDriverStateSubscription?.cancel();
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

    // Listen for WebSocket orders
    _wsOrderSubscription = _wsService.orderStream.listen((orderData) {
      if (orderData['type'] == 'restore_order') {
        print('Restoring current order from WebSocket...');
        print('Order data: $orderData');
        // Handle order restoration
        _orderHandler.handleCurrentOrderStatus(orderData);
        
        // Update current order details for UI
        final orderDetails = orderData['order_details'];
        if (orderDetails != null) {
          setState(() {
            _currentOrderDetails = {
              'order_id': orderDetails['order_id'],
              'restaurant_name': orderDetails['restaurant_name'],
              'pickup_address': orderDetails['pickup_address'],
              'dropoff_address': orderDetails['dropoff_address'],
              'delivery_fee': orderDetails['delivery_fee'].toString(),
              'customer_name': orderDetails['customer_name'],
              'special_instructions': orderDetails['special_instructions'],
              'order_time': orderDetails['order_time'],
            };
          });
        }
      } else if (orderData['type'] == 'order_cancelled') {
        print('Order cancelled: ${orderData['order_id']}');
        final reason = orderData['reason'] ?? 'Order was cancelled';
        
        // Show cancellation notification to driver
        if (mounted) {
          general_utils.showSnackbar(
            context,
            'Order ${orderData['order_id']} has been cancelled: $reason',
            general_utils.SnackBarType.warning,
          );
        }
        
        // Clear current order details and reset UI
        setState(() {
          _currentOrderDetails = null;
          _isOnline = true; // Driver is now available again
        });
        
        // Handle order cancellation in order handler
        _orderHandler.handleOrderCancellation(orderData);
      } else {
        // Handle new incoming orders
        _orderHandler.handleIncomingOrder(orderData);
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
    
    // Listen for driver state changes
    _wsDriverStateSubscription = _wsService.driverStateStream.listen((driverState) {
      setState(() {
        // Update location tracking based on driver state
        _isLocationTracking = driverState == DriverState.enRoutePickup || 
                             driverState == DriverState.orderReadyForPickup ||
                             driverState == DriverState.enRouteDelivery;
      });
      
      // Show notifications for state changes
      if (driverState == DriverState.enRoutePickup || 
          driverState == DriverState.orderReadyForPickup ||
          driverState == DriverState.enRouteDelivery) {
        _showDeliveryStartedNotification();
      } else if (driverState == DriverState.available) {
        _showDeliveryEndedNotification();
      }
      
      // Show specific notification when order becomes ready
      if (driverState == DriverState.orderReadyForPickup) {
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
    // Prevent disconnecting during active delivery
    if (_isOnline && _wsService.isInActiveOrder) {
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
        
        // If connected, set driver to available
        if (_wsService.isConnected) {
          _wsService.setAvailable();
        }
        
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
    print('Restoring order state..., wsService: ${_wsService.isConnected}');
    try {
      // Request current order status from WebSocket if connected
      if (_wsService.isConnected) {
        await _orderHandler.restoreCurrentOrder();
      } else {
        // If not connected, fall back to SharedPreferences for now
        final orderStateInfo = await _orderStateManager.restoreOrderStateFromPrefs();
        if (orderStateInfo != null) {
          setState(() {
            _currentOrderDetails = orderStateInfo.orderDetails;
            _isLocationTracking = orderStateInfo.driverState == DriverState.enRoutePickup || 
                                 orderStateInfo.driverState == DriverState.orderReadyForPickup ||
                                 orderStateInfo.driverState == DriverState.enRouteDelivery;
            _isOnline = true; // If we have an active order, we should be online
          });
          
          print('Order state restored from SharedPreferences: ${orderStateInfo.driverState} for order ${orderStateInfo.orderId}');
          
          // Show a notification that we've restored the order
          if (mounted) {
            String stateText;
            switch (orderStateInfo.driverState) {
              case DriverState.enRoutePickup:
                stateText = 'pickup';
                break;
              case DriverState.orderReadyForPickup:
                stateText = 'ready for pickup';
                break;
              case DriverState.enRouteDelivery:
                stateText = 'delivery';
                break;
              default:
                stateText = 'active';
            }
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Restored $stateText order (${orderStateInfo.elapsedTime})'),
                backgroundColor: Colors.blue,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          // No ongoing order, just load any stored details
          _loadCurrentOrderDetails();
        }
      }
    } catch (e) {
      print('Error restoring order state: $e');
      // Fallback to loading order details
      _loadCurrentOrderDetails();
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

  void _markOrderAsPickedUp() async {
    try {
      // Update the WebSocket service state
      _wsService.markOrderAsPickedUp();
      
      // Update the stored state
      await _orderStateManager.markAsPickedUp();
      setState(() {
        
      });
      // Show confirmation
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as picked up! Now en route to delivery.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error marking order as picked up: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().contains('not ready') 
                ? 'Order is not ready for pickup yet' 
                : 'Error updating order status'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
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
              
              // Current delivery section
              if (_isOnline && _isLocationTracking && _currentOrderDetails != null)
                ActiveOrderCard(
                  order: Order.fromJson(_currentOrderDetails!),
                  driverState: _wsService.driverState,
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
