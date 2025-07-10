import 'package:delivery_driver_app/components/order_notification_overlay.dart';
import 'package:delivery_driver_app/components/status_card.dart';
import 'package:delivery_driver_app/components/waiting_for_order.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:delivery_driver_app/services/order_api_service.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'dart:async';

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
  final _orderApiService = OrderApiService();
  
  bool _isOnline = false;
  bool _isLocationTracking = false;
  bool _isWebSocketConnected = false;
  WebSocketState _currentWebSocketState = WebSocketState.disconnected;
  List<Order> _pendingOrders = [];
  Order? _currentOrder;
  Timer? _orderTimer;
  int _orderTimeRemaining = 30;
  bool _isProcessingOrder = false;
  
  StreamSubscription? _fcmSubscription;
  StreamSubscription? _wsStateSubscription;
  StreamSubscription? _wsErrorSubscription;
  StreamSubscription? _wsOrderSubscription;
  @override
  void initState() {
    super.initState();
    _wsService = widget.wsService; // Use the passed WebSocket service
    
    // Initialize online status based on current WebSocket state
    _isOnline = _wsService.isConnected;
    _isWebSocketConnected = _wsService.isConnected;
    _currentWebSocketState = _wsService.currentState;
    _isLocationTracking = _wsService.driverState == DriverState.enRoutePickup || 
                         _wsService.driverState == DriverState.enRouteDelivery;
    
    _initializeServices();
  }

  @override
  void dispose() {
    _orderTimer?.cancel();
    _fcmSubscription?.cancel();
    _wsStateSubscription?.cancel();
    _wsErrorSubscription?.cancel();
    _wsOrderSubscription?.cancel();
    // DO NOT call _wsService.forceDisconnect() here - let the parent handle it
    super.dispose();
  }

  Future<void> _initializeServices() async {
    // Initialize FCM service
    await _fcmService.initialize();
    
    // Listen for FCM messages (for other notifications, not orders)
    _fcmSubscription = _fcmService.messageStream.listen((message) {
      _handleFCMMessage(message);
    });

    // Listen for WebSocket orders
    _wsOrderSubscription = _wsService.orderStream.listen((orderData) {
      _handleIncomingOrder(orderData);
    });

    // Listen for WebSocket state changes
    _wsStateSubscription = _wsService.stateStream.listen((state) {
      setState(() {
        _currentWebSocketState = state;
        _isWebSocketConnected = state == WebSocketState.connected;
      });
      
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    });
    
    // Listen for WebSocket delivery mode changes
    _wsService.stateStream.listen((state) {
      // Update UI when delivery mode changes
      final isInActiveOrder = _wsService.driverState == DriverState.enRoutePickup || 
                             _wsService.driverState == DriverState.enRouteDelivery;
      if (isInActiveOrder != _isLocationTracking) {
        setState(() {
          _isLocationTracking = isInActiveOrder;
        });
        
        if (isInActiveOrder) {
          _showDeliveryStartedNotification();
        } else {
          _showDeliveryEndedNotification();
        }
      }
    });
  }

  void _handleIncomingOrder(Map<String, dynamic> orderData) {
    try {
      // Create order from WebSocket data
      orderData = orderData['order_details'] ?? orderData; // Handle different formats
      if (orderData.containsKey('order_id')) {
        final order = Order.fromMap(orderData);
        setState(() {
          _pendingOrders.add(order);
        });
        _showOrderNotification(order);
      }
    } catch (e) {
      print('Error parsing incoming order: $e');
    }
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
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(messageData['message'] ?? 'New notification'),
                backgroundColor: Colors.blue,
                duration: const Duration(seconds: 3),
              ),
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

  void _showOrderNotification(Order order) {
    if (_currentOrder != null) {
      // If there's already an order being displayed, add to pending list
      return;
    }

    setState(() {
      _currentOrder = order;
      _orderTimeRemaining = 30;
    });

    // Start countdown timer
    _orderTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _orderTimeRemaining--;
      });

      if (_orderTimeRemaining <= 0) {
        _declineOrder();
        timer.cancel();
      }
    });
  }

  void _acceptOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    setState(() {
      _isProcessingOrder = true;
    });

    _orderTimer?.cancel();
    
    try {
      // Send order acceptance through WebSocket
      _wsService.sendOrderAccepted(_currentOrder!.id);
      
      // Get driver ID from preferences
      final driverId = _prefs.getInt('driver_id')?.toString();
      if (driverId != null) {
        _wsService.acceptOrder(_currentOrder!.id, driverId);
      }
      
      // Start location tracking for the accepted order
      _startLocationTracking();
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order accepted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      
      setState(() {
        _currentOrder = null;
        _orderTimeRemaining = 30;
        _isProcessingOrder = false;
      });
      
    } catch (e) {
      print('Error accepting order: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error occurred'),
          backgroundColor: Colors.red,
        ),
      );
      
      setState(() {
        _isProcessingOrder = false;
      });
    }

    // Show next pending order if any
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      _showOrderNotification(nextOrder);
    }
  }

  void _declineOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    setState(() {
      _isProcessingOrder = true;
    });

    _orderTimer?.cancel();
    
    try {
      // Send order denial through WebSocket
      _wsService.sendOrderDenied(_currentOrder!.id, reason: 'Declined by driver');
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order declined'),
          backgroundColor: Colors.orange,
        ),
      );
      
    } catch (e) {
      print('Error declining order: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error occurred'),
          backgroundColor: Colors.red,
        ),
      );
    }
    
    setState(() {
      _currentOrder = null;
      _orderTimeRemaining = 30;
      _isProcessingOrder = false;
    });

    // Show next pending order if any
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      _showOrderNotification(nextOrder);
    }
  }

  void _toggleOnlineStatus() async {
    // Prevent disconnecting during active delivery
    if (_isOnline && _wsService.isInActiveOrder) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cannot go offline during active delivery'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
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
        await Future.delayed(const Duration(milliseconds: 500));
        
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to connect to server: ${e.toString()}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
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
  }

  void _stopLocationTracking() async {
    setState(() {
      _isLocationTracking = false;
    });
    
    // Complete the delivery if there's an active order
    final currentOrderId = _prefs.getInt('current_order_id');
    if (currentOrderId != null) {
      try {
        final result = await _orderApiService.completeDelivery(currentOrderId.toString());
        
        if (result['success']) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Delivery completed successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Failed to complete delivery'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        print('Error completing delivery: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Network error occurred'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
    
    setState(() {
      _isLocationTracking = false;
    });
  }

  void _showDeliveryStartedNotification() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delivery started! Location tracking is now active.'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showDeliveryEndedNotification() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delivery completed! Location tracking stopped.'),
          backgroundColor: Colors.blue,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }



  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Main content
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header section
                  _buildHeader(),
                  const SizedBox(height: 20),
                  
                  // Status cards
                  StatusCard(
                    currentWebSocketState: _currentWebSocketState,
                    isLocationTracking: _isLocationTracking,
                  ),
                  const SizedBox(height: 20),
                  
                  // Online/Offline toggle
                  _buildOnlineToggle(),
                  const SizedBox(height: 20),
                  
                  // Current delivery section
                  if (_isOnline && _isLocationTracking)
                    _buildCurrentDeliverySection(),
                  
                  // Order history or empty state
                  if (_isOnline && !_isLocationTracking)
                    WaitingForOrder(),
                  
                  // Debug section (for development)
                  if (!_isOnline)
                    _buildDebugSection(),
                ],
              ),
            ),
            
            // Order notification overlay
            if (_currentOrder != null)
              OrderNotificationOverlay(
                currentOrder: _currentOrder!,
                orderTimeRemaining: _orderTimeRemaining,
                isProcessingOrder: _isProcessingOrder,
                acceptOrder: _acceptOrder,
                declineOrder: _declineOrder,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.delivery_dining, color: Colors.white, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child:              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GbeWa Driver',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Ready to deliver orders',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ],
              ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _isOnline ? Colors.green : Colors.red,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _isOnline ? 'ONLINE' : 'OFFLINE',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  

  Widget _buildOnlineToggle() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            _isOnline ? Icons.work : Icons.work_off,
            color: _isOnline ? Colors.green : Colors.grey,
            size: 32,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _wsService.isInActiveOrder ? 'Delivery Mode - Location Tracking Active' : 
                  (_isOnline ? (_wsService.isReconnecting ? 'Reconnecting...' : 'You are online') : 'You are offline'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _wsService.isInActiveOrder ? 'Cannot disconnect during delivery' :
                  (_isOnline ? 
                    (_wsService.isReconnecting ? 'Attempting to reconnect to server' : 'Ready to receive orders') : 
                    _isWebSocketConnected ? 'Tap to go online' : 'Tap to try connecting'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isOnline,
            onChanged: _wsService.isInActiveOrder ? null : (value) => _toggleOnlineStatus(),
            activeColor: Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentDeliverySection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping, color: Colors.blue, size: 24),
              const SizedBox(width: 8),
              Text(
                'Active Delivery',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Location tracking is active. Your location is being shared with the customer.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _stopLocationTracking,
            icon: const Icon(Icons.stop),
            label: const Text('Complete Delivery'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  

  // Test method to simulate receiving an order (for development)
  void _simulateIncomingOrder() {
    final testOrder = Order(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      restaurantName: 'Test Restaurant',
      customerName: 'John Doe',
      pickupAddress: '123 Restaurant St, City',
      deliveryAddress: '456 Customer Ave, City',
      deliveryFee: 100.0,
      orderTime: DateTime.now(),
      specialInstructions: 'Ring doorbell twice',
    );
    
    setState(() {
      _pendingOrders.add(testOrder);
    });
    
    _showOrderNotification(testOrder);
  }

  Widget _buildDebugSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Test Controls',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: _simulateIncomingOrder,
                icon: const Icon(Icons.notifications),
                label: const Text('Test Order'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}