import 'dart:async';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/components/order_dialog.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;

/// Updated OrderHandler to work with the new WebSocket service
/// 
/// This class handles order-related operations and adapts between the old Order model
/// and the new WebSocket communication system. It will be gradually updated to fully
/// use the new assignment-based system.
class OrderHandler {
  final BuildContext context;
  final WsService wsService; // Now uses the new WsService
  final SharedPreferencesService prefs;
  final VoidCallback onLocationTrackingStart;
  
  Order? _currentOrder;
  List<Order> _pendingOrders = [];
  Timer? _orderTimer;
  int _orderTimeRemaining = 20; // Updated to match new flow timeout
  bool _isProcessingOrder = false;
  
  OrderHandler({
    required this.context,
    required this.wsService,
    required this.prefs,
    required this.onLocationTrackingStart,
  });

  /// LEGACY METHOD - Will be removed when UI is updated
  /// The new WebSocket service handles state restoration automatically
  Future<void> restoreCurrentOrder() async {
    print('[ORDER_HANDLER] Legacy restore method called - state restoration now handled by WebSocket service');
    // The new service handles restoration automatically on connection
  }

  /// LEGACY METHOD - Will be removed when UI is updated
  /// Order status handling is now done through assignment streams
  void handleCurrentOrderStatus(Map<String, dynamic> data) {
    print('[ORDER_HANDLER] Legacy method - order status now handled by assignment stream');
    // This will be removed as the UI transitions to using assignment streams
  }

  /// LEGACY METHOD - Will be updated to work with new cancellation system
  /// Order cancellations are now handled automatically by the WebSocket service
  void handleOrderCancellation(Map<String, dynamic> data) {
    print('[ORDER_HANDLER] Legacy cancellation handler called');
    
    try {
      final orderId = data['order_id'];
      final reason = data['reason'] ?? 'Order was cancelled';
      
      print('Order $orderId cancelled: $reason');
      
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

  /// LEGACY METHOD - Show order notification dialog
  /// This will eventually be replaced by the new assignment request handling
  void showOrderNotification(Order order) {
    if (_currentOrder != null) {
      // If there's already an order being displayed, add to pending list
      _pendingOrders.add(order);
      return;
    }

    _currentOrder = order;
    _orderTimeRemaining = 20; // Updated to match new flow timeout (20 seconds)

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

  /// LEGACY METHOD - Being updated to use new WebSocket service
  /// This method handles order acceptance and will transition to the new flow
  void acceptOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    print('[ORDER_HANDLER] Accepting order: ${_currentOrder!.id}');
    try {
      // Store order details in SharedPreferences for legacy compatibility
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
      await prefs.setDriverState('onAssignment'); // Updated to use new states
      await prefs.setOrderStartTime(DateTime.now()); // Store start time
      
      // Use new WebSocket service method for order acceptance
      await wsService.acceptOrder(_currentOrder!.id);
      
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
      
      _orderTimeRemaining = 20; // Reset to new timeout value
      _isProcessingOrder = false;
      
    } catch (e) {
      print('[ORDER_HANDLER] Error accepting order: $e');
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

  /// LEGACY METHOD - Being updated to use new WebSocket service
  /// This method handles order rejection and will transition to the new flow
  void declineOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    try {
      // Use new WebSocket service method for order rejection
      await wsService.rejectOrder(_currentOrder!.id, reason: 'Declined by driver');
      
      // Show success message
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Order declined',
          general_utils.SnackBarType.success,
        );
      }
      
    } catch (e) {
      print('[ORDER_HANDLER] Error declining order: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to decline order: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
    
    _currentOrder = null;
    _orderTimeRemaining = 20; // Reset to new timeout value
    _isProcessingOrder = false;

    // Show next pending order if any
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      showOrderNotification(nextOrder);
    }
  }

  /// LEGACY METHOD - Being updated to use new WebSocket service
  /// This method handles delivery completion and will transition to the new flow
  void sendCompleteDelivery(String code) async {
    print('[ORDER_HANDLER] Completing delivery with code: $code');
    print('[ORDER_HANDLER] Current order: $_currentOrder, Processing: $_isProcessingOrder');
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    
    try {
      print('[ORDER_HANDLER] Completing delivery for order: ${_currentOrder!.id} with code: $code');
      
      // Use new WebSocket service method for delivery completion
      await wsService.completeDelivery(_currentOrder!.id, code);
      
      // Clear stored order details
      await prefs.clearOrderDetails();
      
    } catch (e) {
      print('[ORDER_HANDLER] Error completing delivery: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to complete delivery: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
    
    _currentOrder = null;
    _orderTimeRemaining = 20; // Reset to new timeout value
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
