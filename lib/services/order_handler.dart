import 'dart:async';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/components/order_dialog.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;

class OrderHandler {
  final BuildContext context;
  final WsService wsService;
  final SharedPreferencesService prefs;
  final VoidCallback onLocationTrackingStart;
  
  Order? _currentOrder;
  List<Order> _pendingOrders = [];
  Timer? _orderTimer;
  int _orderTimeRemaining = 30;
  bool _isProcessingOrder = false;
  
  OrderHandler({
    required this.context,
    required this.wsService,
    required this.prefs,
    required this.onLocationTrackingStart,
  });

  /// Restore current order from WebSocket if any
  Future<void> restoreCurrentOrder() async {
    try {
      // Request current order status from server
      wsService.requestCurrentOrderStatus();
      
      // The response will be handled by the WebSocket service
      // which will update the driver state accordingly
    } catch (e) {
      print('Error restoring current order: $e');
    }
  }

  /// Handle current order status response from WebSocket
  void handleCurrentOrderStatus(Map<String, dynamic> data) {
    print('order_handler.dart: Handling current order status: $data');
    try {
      final ongoingDelivery = data['satus'] == 'preparing' || data['status'] == 'ready' || data['status'] == 'on_the_way';
      if (ongoingDelivery) {
        final orderData = data['order_details'];
        print('order_handler.dart: Restoring current order from WebSocket...');
        print('order_handler.dart: Order data: $orderData');
        if (orderData != null) {
          _currentOrder = Order.fromJson(orderData);
          print('Restored current order: ${_currentOrder!.id}');
          
          // Update SharedPreferences with restored order
          _storeOrderDetails(_currentOrder!);
        }
      } else {
        print('No ongoing order found, resetting current order.');
        // No active order, clear any stored order details
        _currentOrder = null;
        prefs.clearOrderDetails();
      }
    } catch (e) {
      print('Error handling current order status: $e');
    }
  }

  /// Handle order cancellation from WebSocket
  void handleOrderCancellation(Map<String, dynamic> data) {
    try {
      final orderId = data['order_id'];
      final reason = data['reason'] ?? 'Order was cancelled';
      
      print('Order $orderId cancelled: $reason');
      
      // Send acknowledgment to server
      wsService.sendOrderCancellationAck(orderId);
      
      // Clear current order if it matches the cancelled order
      if (_currentOrder != null && _currentOrder!.id == orderId) {
        _currentOrder = null;
        _orderTimer?.cancel();
        _isProcessingOrder = false;
        
        // Show cancellation notification to driver
        if (context.mounted) {
          general_utils.showSnackbar(
            context,
            'Order cancelled: $reason',
            general_utils.SnackBarType.warning,
          );
        }
      }
      
      // Remove from pending orders if present
      _pendingOrders.removeWhere((order) => order.id == orderId);
      
    } catch (e) {
      print('Error handling order cancellation in OrderHandler: $e');
    }
  }

  /// Store order details in SharedPreferences
  Future<void> _storeOrderDetails(Order order) async {
    final orderDetails = {
      'order_id': order.id,
      'restaurant_name': order.restaurantName,
      'pickup_address': order.pickupAddress,
      'dropoff_address': order.deliveryAddress,
      'delivery_fee': order.deliveryFee.toString(),
      'customer_name': order.customerName,
      'special_instructions': order.specialInstructions,
      'order_time': order.orderTime.toIso8601String(),
    };
    
    await prefs.setJson('current_order_details', orderDetails);
    await prefs.setInt('current_order_id', int.parse(order.id));
  }

  // Getters
  Order? get currentOrder => _currentOrder;
  List<Order> get pendingOrders => _pendingOrders;
  int get orderTimeRemaining => _orderTimeRemaining;
  bool get isProcessingOrder => _isProcessingOrder;

  void handleIncomingOrder(Map<String, dynamic> orderData) {
    try {
      // Create order from WebSocket data
      orderData = orderData['order_details'] ?? orderData; // Handle different formats
      if (orderData.containsKey('order_id')) {
        final order = Order.fromJson(orderData);
        print("Incoming order: ${order.id}, ${order.restaurantName}");
        showOrderNotification(order);
      }
    } catch (e) {
      print('Error parsing incoming order: $e');
    }
  }

  void showOrderNotification(Order order) {
    if (_currentOrder != null) {
      // If there's already an order being displayed, add to pending list
      _pendingOrders.add(order);
      return;
    }

    _currentOrder = order;
    _orderTimeRemaining = 30;

    // Show the order alert dialog
    _showOrderDialog(order);

    // Start countdown timer
    _orderTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _orderTimeRemaining--;

      if (_orderTimeRemaining <= 0) {
        declineOrder();
        timer.cancel();
      }
    });
  }

  void _showOrderDialog(Order order) {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent dismissing by tapping outside
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return OrderDialog(
              order: order,
              timeRemaining: _orderTimeRemaining,
              isProcessingOrder: _isProcessingOrder,
              onAccept: acceptOrder,
              onDecline: declineOrder,
            );
          },
        );
      },
    );
  }

  void acceptOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    print('Accepting order: ${_currentOrder!.id}, $_currentOrder');
    try {
      // Store order details in SharedPreferences
      final orderDetails = {
        'order_id': _currentOrder!.id,
        'restaurant_name': _currentOrder!.restaurantName,
        'pickup_address': _currentOrder!.pickupAddress,
        'dropoff_address': _currentOrder!.deliveryAddress,
        'delivery_fee': _currentOrder!.deliveryFee.toString(),
        'customer_name': _currentOrder!.customerName,
        'special_instructions': _currentOrder!.specialInstructions,
        'order_time': _currentOrder!.orderTime.toIso8601String(),
      };
      
      await prefs.setJson('current_order_details', orderDetails);
      await prefs.setInt('current_order_id', int.parse(_currentOrder!.id));
      await prefs.setDriverState('enRoutePickup'); // Store initial state
      await prefs.setOrderStartTime(DateTime.now()); // Store start time
      
      // Send order acceptance through WebSocket
      wsService.sendOrderAccepted(_currentOrder!.id);
      
      // Get driver ID from preferences
      final driverId = prefs.getInt('driver_id')?.toString();
      if (driverId != null) {
        wsService.acceptOrder(_currentOrder!.id, driverId);
      }
      
      // Start location tracking for the accepted order
      onLocationTrackingStart();
      
      // Show success message
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Order accepted',
          general_utils.SnackBarType.success,
        );
      }
      
      // _currentOrder = null;
      _orderTimeRemaining = 30;
      _isProcessingOrder = false;
      
    } catch (e) {
      print('Error accepting order: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to accept order: $e',
          general_utils.SnackBarType.error,
        );
      }
      
      _isProcessingOrder = false;
    }

    // Show next pending order if any
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      showOrderNotification(nextOrder);
    }
  }

  void declineOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    try {
      // Send order denial through WebSocket
      wsService.sendOrderDenied(_currentOrder!.id, reason: 'Declined by driver');
      
      // Show success message
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Order declined',
          general_utils.SnackBarType.success,
        );
      }
      
    } catch (e) {
      print('Error declining order: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to decline order: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
    
    _currentOrder = null;
    _orderTimeRemaining = 30;
    _isProcessingOrder = false;

    // Show next pending order if any
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      showOrderNotification(nextOrder);
    }
  }

  // complete the delivery process
  void sendCompleteDelivery(String code) async {
    print('In sendCompleteDelivery with code: $code');
    print('Current order: $_currentOrder, Processing: $_isProcessingOrder');
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    
    try {
      print('Completing delivery for order: ${_currentOrder!.id} with code: $code');
      // Send delivery completion through WebSocket
      wsService.sendOrderDeliveredConfirmation(_currentOrder!.id, code);
      
      // Clear stored order details
      await prefs.clearOrderDetails();
      
    } catch (e) {
      print('Error completing delivery: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to complete delivery: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
    
    _currentOrder = null;
    _orderTimeRemaining = 30;
    _isProcessingOrder = false;
  }

  // Test method to simulate receiving an order (for development)
  void simulateIncomingOrder() {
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
    
    _pendingOrders.add(testOrder);
    showOrderNotification(testOrder);
  }

  void dispose() {
    _orderTimer?.cancel();
  }
}
