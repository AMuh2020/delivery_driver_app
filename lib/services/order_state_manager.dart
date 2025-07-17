import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/services/ws_service.dart';

class OrderStateManager {
  final SharedPreferencesService _prefs;
  final WsService _wsService;

  OrderStateManager({
    required SharedPreferencesService prefs,
    required WsService wsService,
  }) : _prefs = prefs, _wsService = wsService;

  /// Check if there's an ongoing order and restore the state
  Future<OrderStateInfo?> restoreOrderStateFromPrefs() async {
    try {
      final orderDetails = _prefs.getJson('current_order_details');
      final orderId = _prefs.getInt('current_order_id');
      final driverState = _prefs.getDriverState();
      final orderStartTime = _prefs.getOrderStartTime();

      if (orderDetails != null && orderId != null && driverState != null) {
        // Parse the stored driver state back to enum
        final DriverState state = _parseDriverState(driverState);
        
        // Restore the WebSocket service state
        await _wsService.restoreDriverState(state, orderId.toString());
        
        return OrderStateInfo(
          orderDetails: orderDetails,
          orderId: orderId,
          driverState: state,
          orderStartTime: orderStartTime ?? DateTime.now(),
        );
      }
      
      return null;
    } catch (e) {
      print('Error restoring order state: $e');
      return null;
    }
  }

  /// Update the stored driver state
  Future<void> updateDriverState(DriverState state) async {
    await _prefs.setDriverState(_driverStateToString(state));
  }

  /// Mark order as picked up (transition from enRoutePickup to enRouteDelivery)
  Future<void> markAsPickedUp() async {
    await _prefs.setDriverState('enRouteDelivery');
  }

  /// Clear order state on completion
  Future<void> clearOrderState() async {
    await _prefs.clearOrderDetails();
  }

  /// Convert driver state enum to string
  String _driverStateToString(DriverState state) {
    switch (state) {
      case DriverState.offline:
        return 'offline';
      case DriverState.available:
        return 'available';
      case DriverState.orderAssignmentRequest:
        return 'orderAssignmentRequest';
      case DriverState.enRoutePickup:
        return 'enRoutePickup';
      case DriverState.orderReadyForPickup:
        return 'orderReadyForPickup';
      case DriverState.enRouteDelivery:
        return 'enRouteDelivery';
      case DriverState.orderDelivered:
        return 'orderDelivered';
    }
  }

  /// Parse string back to driver state enum
  DriverState _parseDriverState(String stateString) {
    switch (stateString) {
      case 'offline':
        return DriverState.offline;
      case 'available':
        return DriverState.available;
      case 'orderAssignmentRequest':
        return DriverState.orderAssignmentRequest;
      case 'enRoutePickup':
        return DriverState.enRoutePickup;
      case 'orderReadyForPickup':
        return DriverState.orderReadyForPickup;
      case 'enRouteDelivery':
        return DriverState.enRouteDelivery;
      case 'orderDelivered':
        return DriverState.orderDelivered;
      default:
        return DriverState.available;
    }
  }
}

class OrderStateInfo {
  final Map<String, dynamic> orderDetails;
  final int orderId;
  final DriverState driverState;
  final DateTime orderStartTime;

  OrderStateInfo({
    required this.orderDetails,
    required this.orderId,
    required this.driverState,
    required this.orderStartTime,
  });

  /// Get a human-readable duration since order started
  String get elapsedTime {
    final now = DateTime.now();
    final duration = now.difference(orderStartTime);
    
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
    } else {
      return '${duration.inMinutes}m';
    }
  }

  /// Check if order has been active for too long (might need attention)
  bool get isLongRunning {
    final now = DateTime.now();
    final duration = now.difference(orderStartTime);
    return duration.inHours >= 2; // Flag orders running for 2+ hours
  }
}
