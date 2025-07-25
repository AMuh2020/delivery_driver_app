import 'dart:async';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/components/order_dialog.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;

/// Simplified OrderHandler - UI Presentation Layer Only
/// 
/// This class handles only UI concerns for order dialogs and notifications.
/// All business logic (state management, WebSocket communication, data persistence)
/// is now handled by the WebSocket service.
class OrderHandler {
  final BuildContext context;
  final WsService wsService;
  
  Order? _currentOrder;
  List<Order> _pendingOrders = [];
  Timer? _orderTimer;
  int _orderTimeRemaining = 15; // Match server timeout
  bool _isProcessingOrder = false;
  
  OrderHandler({
    required this.context,
    required this.wsService,
  });

  // Getters for UI state
  Order? get currentOrder => _currentOrder;
  List<Order> get pendingOrders => _pendingOrders;
  bool get isProcessingOrder => _isProcessingOrder;

  /// Show order notification dialog for incoming assignment requests
  void showOrderNotification(Order order) {
    if (_currentOrder != null) {
      // Queue order if dialog is already showing
      _pendingOrders.add(order);
      return;
    }

    _currentOrder = order;
    _orderTimeRemaining = 30; // Match server assignment timeout

    // Show the order dialog
    _showOrderDialog(order); // this also starts the timer
  }

  void _showOrderDialog(Order order) {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent dismissing by tapping outside
      builder: (BuildContext context) {
        return OrderDialog(
          order: order,
          time: _orderTimeRemaining,
          isProcessingOrder: _isProcessingOrder,
          onAccept: acceptOrder,
          onDecline: declineOrder,
          onTimeout: () => {
            declineOrder(),
          },
        );
      },
    );
  }

  /// Accept the current order - delegates to WebSocket service
  void acceptOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    try {
      // for debugging lets skip websocket

      // Delegate to WebSocket service (handles all business logic)
      await wsService.acceptOrder(_currentOrder!.id);
      
      // Show success message
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Order accepted',
          general_utils.SnackBarType.success,
        );
      }
      
    } catch (e) {
      print('[ORDER_HANDLER] Error accepting order: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to accept order: $e',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      _cleanupCurrentOrder();
    }

    // Show next pending order if any
    _showNextPendingOrder();
  }

  /// Decline the current order - delegates to WebSocket service
  void declineOrder() async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    _orderTimer?.cancel();
    Navigator.of(context).pop(); // Close the dialog
    
    try {
      // Delegate to WebSocket service (handles all business logic)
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
    } finally {
      _cleanupCurrentOrder();
    }

    // Show next pending order if any
    _showNextPendingOrder();
  }

  /// Complete delivery with confirmation code - delegates to WebSocket service
  void sendCompleteDelivery(String code) async {
    if (_currentOrder == null || _isProcessingOrder) return;

    _isProcessingOrder = true;
    
    try {
      // Delegate to WebSocket service (handles all business logic)
      await wsService.completeDelivery(_currentOrder!.id, code);
      
    } catch (e) {
      print('[ORDER_HANDLER] Error completing delivery: $e');
      if (context.mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to complete delivery: $e',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      _cleanupCurrentOrder();
    }
  }

  /// Helper method to clean up current order state
  void _cleanupCurrentOrder() {
    _currentOrder = null;
    _orderTimeRemaining = 30;
    _isProcessingOrder = false;
  }

  /// Helper method to show next pending order
  void _showNextPendingOrder() {
    if (_pendingOrders.isNotEmpty) {
      final nextOrder = _pendingOrders.removeAt(0);
      showOrderNotification(nextOrder);
    }
  }

  /// Test method to simulate an incoming order (for development/debugging)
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
    
    showOrderNotification(testOrder);
  }

  /// Cleanup resources when handler is disposed
  void dispose() {
    _orderTimer?.cancel();
  }
}
