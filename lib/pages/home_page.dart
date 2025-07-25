import 'package:delivery_driver_app/components/status_card.dart';
import 'package:delivery_driver_app/components/waiting_for_order.dart';
import 'package:delivery_driver_app/components/driver_header.dart';
import 'package:delivery_driver_app/components/online_toggle.dart';
import 'package:delivery_driver_app/components/completion_code_dialog.dart';
import 'package:delivery_driver_app/components/debug_section.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/services/fcm_message_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/models/order_assignment_request.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/customer_details.dart';
import 'package:delivery_driver_app/models/restaurant_details.dart';
import 'package:delivery_driver_app/models/address_details.dart';

class HomePage extends StatefulWidget {
  final WsService wsService;
  
  const HomePage({super.key, required this.wsService});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final WsService _wsService;
  final _fcmService = FcmMessageService();
  
  // UI State
  bool _isOnline = false;
  bool _isLocationTracking = false;
  bool _isWebSocketConnected = false;
  WebSocketState _currentWebSocketState = WebSocketState.disconnected;
  
  // Current order assignment request (temporary - for 30 second timeout)
  OrderAssignmentRequest? _currentOrderRequest;
  int _orderRequestTimeRemaining = 30;
  Timer? _orderRequestTimer;
  bool _isProcessingOrderRequest = false;
  
  // Current active assignment (persistent until delivered)
  CurrentAssignment? _currentAssignment;
  
  // Subscriptions
  StreamSubscription? _fcmSubscription;
  StreamSubscription? _wsStateSubscription;
  StreamSubscription? _wsErrorSubscription;
  StreamSubscription? _wsOrderRequestSubscription;
  StreamSubscription? _wsAssignmentSubscription;
  StreamSubscription? _wsDriverStatusSubscription;
  StreamSubscription? _wsNotificationSubscription;

  @override
  void initState() {
    super.initState();
    _wsService = widget.wsService;
    
    // Initialize state from WebSocket service
    _isOnline = _wsService.isConnected;
    _isWebSocketConnected = _wsService.isConnected;
    _currentWebSocketState = _wsService.currentState;
    _isLocationTracking = _wsService.isOnAssignment;
    _currentAssignment = _wsService.currentAssignment;
    
    _initializeServices();
  }

  @override
  void dispose() {
    _orderRequestTimer?.cancel();
    _fcmSubscription?.cancel();
    _wsStateSubscription?.cancel();
    _wsErrorSubscription?.cancel();
    _wsOrderRequestSubscription?.cancel();
    _wsAssignmentSubscription?.cancel();
    _wsDriverStatusSubscription?.cancel();
    _wsNotificationSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeServices() async {
    // Listen for FCM messages (for other notifications, not orders)
    _fcmSubscription = _fcmService.messageStream.listen((message) {
      _handleFCMMessage(message);
    });

    // Listen for order assignment requests (30-second timeout)
    _wsOrderRequestSubscription = _wsService.orderAssignmentStream.listen((orderRequest) {
      print('[NEW_HOME_PAGE] Order assignment request received: ${orderRequest.orderId}');
      _showOrderRequestDialog(orderRequest);
    });

    // Listen for current assignment updates (persistent state)
    _wsAssignmentSubscription = _wsService.assignmentStream.listen((assignment) {
      print('[NEW_HOME_PAGE] Assignment update: ${assignment?.orderId} - ${assignment?.phase}');
      setState(() {
        _currentAssignment = assignment;
        _isLocationTracking = assignment != null;
      });
      
      if (assignment != null) {
        _showAssignmentPhaseUpdate(assignment);
      }
    });

    // Listen for WebSocket state changes
    _wsStateSubscription = _wsService.stateStream.listen((state) {
      setState(() {
        _currentWebSocketState = state;
        _isWebSocketConnected = state == WebSocketState.connected;
      });

      // Handle connection state changes
      if (state == WebSocketState.connected) {
        // State restoration is automatic - no need to do anything
        if (!_isOnline) {
          setState(() {
            _isOnline = true;
          });
        }
      } else if (state == WebSocketState.reconnecting && !_isOnline) {
        setState(() {
          _isOnline = true; // Keep switch on during reconnection
        });
      } else if (state == WebSocketState.failed || state == WebSocketState.disconnected) {
        setState(() {
          _isOnline = false;
        });
      }
    });
    
    // Listen for WebSocket connection errors
    _wsErrorSubscription = _wsService.errorStream.listen((errorMessage) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Connection error: $errorMessage',
          general_utils.SnackBarType.error,
        );
      }
    });
    
    // Listen for driver status changes
    _wsDriverStatusSubscription = _wsService.driverStatusStream.listen((driverStatus) {
      setState(() {
        _isLocationTracking = _wsService.driverStatus != DriverStatus.offline;
      });
    });

    // Listen for notifications (order ready, etc.)
    _wsNotificationSubscription = _wsService.notificationStream.listen((notification) {
      _handleNotification(notification);
    });
  }

  void _handleFCMMessage(RemoteMessage message) {
    try {
      final messageData = message.data;
      final messageType = messageData['type'];
      
      switch (messageType) {
        case 'driver_notification':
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

  void _handleNotification(Map<String, dynamic> notification) {
    final type = notification['type'];
    final message = notification['message'] ?? '';
    
    if (mounted) {
      switch (type) {
        case 'ORDER_READY':
          general_utils.showSnackbar(
            context,
            'Order is ready for pickup! $message',
            general_utils.SnackBarType.success,
          );
          break;
        case 'ASSIGNMENT_TIMEOUT':
          general_utils.showSnackbar(
            context,
            'Order assignment timed out',
            general_utils.SnackBarType.warning,
          );
          break;
        default:
          general_utils.showSnackbar(
            context,
            message,
            general_utils.SnackBarType.info,
          );
          break;
      }
    }
  }

  void _showOrderRequestDialog(OrderAssignmentRequest orderRequest) {
    if (_currentOrderRequest != null) {
      // Already showing an order request - this shouldn't happen
      return;
    }

    setState(() {
      _currentOrderRequest = orderRequest;
      _orderRequestTimeRemaining = 30;
      _isProcessingOrderRequest = false;
    });

    // Start countdown timer
    _orderRequestTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      setState(() {
        _orderRequestTimeRemaining--;
      });

      if (_orderRequestTimeRemaining <= 0) {
        _autoRejectOrder();
        timer.cancel();
      }
    });

    // Show dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Column(
              children: [
                // Timer countdown
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _orderRequestTimeRemaining <= 10 ? Colors.red : Colors.orange,
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Text(
                    '$_orderRequestTimeRemaining',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'New Order Available!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildOrderDetailRow('Restaurant', orderRequest.restaurantDetails.name),
                  _buildOrderDetailRow('Restaurant Phone', orderRequest.restaurantDetails.phone),
                  _buildOrderDetailRow('Pickup Location', orderRequest.restaurantDetails.address.fullAddress),
                  _buildOrderDetailRow('Customer', orderRequest.customerDetails.name),
                  _buildOrderDetailRow('Customer Phone', orderRequest.customerDetails.phone),
                  _buildOrderDetailRow('Delivery Location', orderRequest.customerDetails.address.fullAddress),
                  _buildOrderDetailRow('Delivery Fee', '\$${orderRequest.deliveryFee}'),
                  _buildOrderDetailRow('Pickup Time Est.', orderRequest.pickupTimeEstimate),
                  _buildOrderDetailRow('Delivery Time Est.', orderRequest.deliveryTimeEstimate),
                ],
              ),
            ),
            actions: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessingOrderRequest ? null : () => _rejectOrder(orderRequest),
                      icon: _isProcessingOrderRequest 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.close),
                      label: Text(_isProcessingOrderRequest ? 'Processing...' : 'Decline'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessingOrderRequest ? null : () => _acceptOrder(orderRequest),
                      icon: _isProcessingOrderRequest 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.check),
                      label: Text(_isProcessingOrderRequest ? 'Processing...' : 'Accept'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOrderDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _acceptOrder(OrderAssignmentRequest orderRequest) async {
    if (_isProcessingOrderRequest) return;

    setState(() {
      _isProcessingOrderRequest = true;
    });

    try {
      await _wsService.acceptOrder(orderRequest.orderId);
      
      // Close dialog and clear request
      _orderRequestTimer?.cancel();
      if (mounted) {
        Navigator.of(context).pop();
        general_utils.showSnackbar(
          context,
          'Order accepted! Starting pickup phase.',
          general_utils.SnackBarType.success,
        );
      }
      
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to accept order: $e',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      _clearOrderRequest();
    }
  }

  void _rejectOrder(OrderAssignmentRequest orderRequest) async {
    if (_isProcessingOrderRequest) return;

    setState(() {
      _isProcessingOrderRequest = true;
    });

    try {
      await _wsService.rejectOrder(orderRequest.orderId, reason: 'Declined by driver');
      
      // Close dialog and clear request
      _orderRequestTimer?.cancel();
      if (mounted) {
        Navigator.of(context).pop();
        general_utils.showSnackbar(
          context,
          'Order declined',
          general_utils.SnackBarType.info,
        );
      }
      
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to decline order: $e',
          general_utils.SnackBarType.error,
        );
      }
    } finally {
      _clearOrderRequest();
    }
  }

  void _autoRejectOrder() async {
    if (_currentOrderRequest == null || _isProcessingOrderRequest) return;

    setState(() {
      _isProcessingOrderRequest = true;
    });

    try {
      await _wsService.rejectOrder(_currentOrderRequest!.orderId, reason: 'Timeout');
      
      if (mounted) {
        Navigator.of(context).pop();
        general_utils.showSnackbar(
          context,
          'Order automatically declined (timeout)',
          general_utils.SnackBarType.warning,
        );
      }
      
    } catch (e) {
      print('Error auto-rejecting order: $e');
    } finally {
      _clearOrderRequest();
    }
  }

  void _clearOrderRequest() {
    setState(() {
      _currentOrderRequest = null;
      _orderRequestTimeRemaining = 30;
      _isProcessingOrderRequest = false;
    });
    _orderRequestTimer?.cancel();
  }

  void _showAssignmentPhaseUpdate(CurrentAssignment assignment) {
    String phaseMessage = _getPhaseDisplayMessage(assignment.phase);
    
    if (mounted && phaseMessage.isNotEmpty) {
      general_utils.showSnackbar(
        context,
        phaseMessage,
        general_utils.SnackBarType.info,
      );
    }
  }

  String _getPhaseDisplayMessage(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'Order assigned! Navigate to restaurant.';
      case AssignmentPhase.enRoutePickup:
        return 'En route to pickup location.';
      case AssignmentPhase.readyForPickup:
        return 'Order is ready for pickup!';
      case AssignmentPhase.enRouteDelivery:
        return 'Order picked up! En route to delivery.';
      case AssignmentPhase.delivered:
        return 'Order delivered successfully!';
    }
  }

  void _toggleOnlineStatus() async {
    // Prevent disconnecting during active delivery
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
    } else {
      // Going online
      setState(() {
        _isOnline = true;
      });
      
      try {
        _wsService.connect();
      } catch (e) {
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

  void _markOrderAsPickedUp() async {
    if (_currentAssignment == null) return;

    try {
      await _wsService.confirmOrderPickup(_currentAssignment!.orderId);
      
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Order marked as picked up! Now en route to delivery.',
          general_utils.SnackBarType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to mark order as picked up: $e',
          general_utils.SnackBarType.error,
        );
      }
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
    if (_currentAssignment == null) return;

    try {
      await _wsService.completeDelivery(_currentAssignment!.orderId, code);
      
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Delivery completed successfully!',
          general_utils.SnackBarType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        general_utils.showSnackbar(
          context,
          'Failed to complete delivery: $e',
          general_utils.SnackBarType.error,
        );
      }
    }
  }

  void _simulateOrder() {
    // Create a test order request for development
    final testRequest = OrderAssignmentRequest(
      orderId: 'test_${DateTime.now().millisecondsSinceEpoch}',
      deliveryFee: '15.50',
      pickupTimeEstimate: '15 mins',
      deliveryTimeEstimate: '25 mins',
      customerDetails: CustomerDetails(
        name: 'Test Customer',
        phone: '+1234567890',
        address: AddressDetails(
          street: '456 Customer Ave',
          city: 'Test City',
          state: 'TS',
          zip: '12345',
          longitude: -0.1276,
          latitude: 51.5074,
        ),
      ),
      restaurantDetails: RestaurantDetails(
        name: 'Test Restaurant',
        phone: '+0987654321',
        address: AddressDetails(
          street: '123 Restaurant St',
          city: 'Test City',
          state: 'TS',
          zip: '12345',
          longitude: -0.1275,
          latitude: 51.5073,
        ),
      ),
    );

    _showOrderRequestDialog(testRequest);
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
              if (_currentAssignment != null)
                _buildActiveAssignmentCard(),
              
              // Waiting for orders state
              if (_isOnline && !_isLocationTracking && _currentAssignment == null)
                const WaitingForOrder(),
              
              // Debug section (for development)
              if (!_isOnline)
                DebugSection(
                  onSimulateOrder: _simulateOrder,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveAssignmentCard() {
    if (_currentAssignment == null) return const SizedBox.shrink();

    final assignment = _currentAssignment!;
    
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
          // Status header
          Row(
            children: [
              Icon(
                assignment.phase == AssignmentPhase.enRoutePickup ||
                assignment.phase == AssignmentPhase.readyForPickup
                    ? Icons.restaurant 
                    : Icons.local_shipping,
                color: Colors.blue,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                _getPhaseDisplayText(assignment.phase),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getPhaseColor(assignment.phase),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getPhaseLabel(assignment.phase),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Order details
          _buildOrderDetailRow('Order ID', assignment.orderId),
          _buildOrderDetailRow('Restaurant', assignment.restaurantDetails.name),
          _buildOrderDetailRow('Restaurant Phone', assignment.restaurantDetails.phone),
          _buildOrderDetailRow('Pickup Location', assignment.restaurantDetails.address.fullAddress),
          _buildOrderDetailRow('Customer', assignment.customerDetails.name),
          _buildOrderDetailRow('Customer Phone', assignment.customerDetails.phone),
          _buildOrderDetailRow('Delivery Location', assignment.customerDetails.address.fullAddress),
          _buildOrderDetailRow('Delivery Fee', '\$${assignment.deliveryFee}'),
          
          const SizedBox(height: 16),
          
          // Action buttons
          Row(
            children: [
              if (assignment.phase == AssignmentPhase.enRoutePickup)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: null, // Disabled until order is ready
                    icon: const Icon(Icons.schedule),
                    label: const Text('Waiting for Order Ready...'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              
              if (assignment.phase == AssignmentPhase.readyForPickup)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _markOrderAsPickedUp,
                    icon: const Icon(Icons.check_circle),
                    label: const Text('Mark as Picked Up'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              
              if (assignment.phase == AssignmentPhase.enRouteDelivery)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _showCompletionCodeDialog,
                    icon: const Icon(Icons.delivery_dining),
                    label: const Text('Complete Delivery'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _getPhaseDisplayText(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'Order Assigned';
      case AssignmentPhase.enRoutePickup:
        return 'En Route to Pickup';
      case AssignmentPhase.readyForPickup:
        return 'Order Ready for Pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'En Route to Delivery';
      case AssignmentPhase.delivered:
        return 'Delivered';
    }
  }

  String _getPhaseLabel(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'ASSIGNED';
      case AssignmentPhase.enRoutePickup:
        return 'PICKUP';
      case AssignmentPhase.readyForPickup:
        return 'READY';
      case AssignmentPhase.enRouteDelivery:
        return 'DELIVERY';
      case AssignmentPhase.delivered:
        return 'DELIVERED';
    }
  }

  Color _getPhaseColor(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return Colors.blue;
      case AssignmentPhase.enRoutePickup:
        return Colors.orange;
      case AssignmentPhase.readyForPickup:
        return Colors.blue;
      case AssignmentPhase.enRouteDelivery:
        return Colors.green;
      case AssignmentPhase.delivered:
        return Colors.grey;
    }
  }
}
