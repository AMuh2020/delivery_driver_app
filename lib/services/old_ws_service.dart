import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'location_service.dart';
import 'shared_preferences_service.dart';
import 'package:delivery_driver_app/globals.dart' as globals;

/// WebSocket connection states
enum WebSocketState {
  disconnected,  // Initial state or manually disconnected
  connecting,    // Attempting to connect
  connected,     // Successfully connected and ready to send data
  reconnecting,  // Connection lost, attempting to reconnect
  failed,        // Connection failed and won't retry
}

/// Driver availability states
enum DriverState {
  offline,              // Driver is not available
  available,            // Driver is online and ready to receive orders
  orderAssignmentRequest,    // Driver has been assigned an order (deciding to accept/deny)
  enRoutePickup,       // Driver has accepted and is going to pickup location
  orderReadyForPickup, // Order is ready for pickup at restaurant
  enRouteDelivery,     // Driver has picked up order and is going to delivery location
  orderDelivered,     // Order has been delivered
}

/// Simple WebSocket service for sending location updates to the backend
/// 
/// How it works:
/// 1. Call connect() to start - tries to connect once, stops if it fails
/// 2. If connected and connection is lost, automatically tries to reconnect
/// 3. While connected, periodically sends location updates
/// 4. Call disconnect() to stop everything
class OldWsService {
  static final OldWsService _instance = OldWsService._internal();
  factory OldWsService() => _instance;
  OldWsService._internal();

  // WebSocket connection
  WebSocketChannel? _channel;
  
  // Services
  final LocationService _locationService = LocationService();
  final SharedPreferencesService _prefs = SharedPreferencesService();
  
  // Timers
  Timer? _reconnectTimer;
  Timer? _locationTimer;
  
  // Configuration
  final String _wsUrl = 'ws://${globals.host}/ws/driver/';
  final Duration _reconnectDelay = const Duration(seconds: 5);
  final Duration _availableLocationUpdateInterval = const Duration(seconds: 40);    // When available
  final Duration _enRoutePickupLocationUpdateInterval = const Duration(seconds: 15); // En route to pickup
  final Duration _enRouteDeliveryLocationUpdateInterval = const Duration(seconds: 5); // En route to delivery
  final int _maxReconnectAttempts = 5; // Maximum number of reconnect attempts
  
  // Connection attempt tracking
  int _reconnectAttempts = 0;
  bool _manuallyDisconnected = false; // Track if user manually disconnected
  
  // Driver state management
  DriverState _driverState = DriverState.offline;
  String? _currentOrderId;
  DriverState get driverState => _driverState;
  String? get currentOrderId => _currentOrderId;
  bool get isOrderReadyForPickup => _driverState == DriverState.orderReadyForPickup;
  int get reconnectAttempts => _reconnectAttempts; // For debugging/monitoring
  bool get isInActiveOrder => _driverState == DriverState.enRoutePickup || 
                              _driverState == DriverState.orderReadyForPickup ||
                              _driverState == DriverState.enRouteDelivery;
  bool get isReconnecting => _state == WebSocketState.reconnecting;
  
  // State management
  WebSocketState _state = WebSocketState.disconnected;
  WebSocketState get currentState => _state;
  
  // State notifications
  final StreamController<WebSocketState> _stateController = 
      StreamController<WebSocketState>.broadcast();
  Stream<WebSocketState> get stateStream => _stateController.stream;
  
  // Error notifications
  final StreamController<String> _errorController = 
      StreamController<String>.broadcast();
  Stream<String> get errorStream => _errorController.stream;

  // Incoming order notifications
  final StreamController<Map<String, dynamic>> _orderController = 
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get orderStream => _orderController.stream;

  // Driver state notifications
  final StreamController<DriverState> _driverStateController = 
      StreamController<DriverState>.broadcast();
  Stream<DriverState> get driverStateStream => _driverStateController.stream;

  /// Start the WebSocket connection
  /// Will try to connect once, if it fails it stops
  /// During active order, connection is managed automatically
  void connect() {
    print('WebSocket URL: $_wsUrl');
    if (_driverState == DriverState.enRoutePickup || 
        _driverState == DriverState.orderReadyForPickup ||
        _driverState == DriverState.enRouteDelivery) {
      print('Cannot manually connect during active order - connection is managed automatically');
      return;
    }
    
    _manuallyDisconnected = false; // User is manually connecting
    _internalConnect();
  }

  /// Internal connect method used by both manual and delivery mode
  void _internalConnect() {
    if (_state == WebSocketState.connecting || _state == WebSocketState.connected) {
      return; // Already connecting or connected
    }
    
    // Reset reconnect attempts for new connection
    _reconnectAttempts = 0;
    _setState(WebSocketState.connecting);
    _attemptConnection();
  }

  /// Stop the WebSocket connection and all timers
  void disconnect() {
    if (_driverState == DriverState.enRoutePickup || 
        _driverState == DriverState.orderReadyForPickup ||
        _driverState == DriverState.enRouteDelivery) {
      print('Cannot disconnect during active order');
      return;
    }
    
    _manuallyDisconnected = true; // User is manually disconnecting
    _setState(WebSocketState.disconnected);
    _setDriverState(DriverState.offline);
    _cleanup();
  }

  /// Accept an order - driver state changes to en route pickup
  void acceptOrder(String orderId, String driverId) {
    _currentOrderId = orderId;
    _prefs.setOrderReadyForPickup(false);
    _setDriverState(DriverState.enRoutePickup);
    
    // Restart location updates with pickup interval
    if (_state == WebSocketState.connected) {
      _startLocationUpdates();
    }
    
    print('Order accepted: $orderId, driver: $driverId - en route to pickup');
  }

  /// Confirm order pickup - driver state changes to en route delivery
  void confirmOrderPickup() {
    _setDriverState(DriverState.enRouteDelivery);
    
    // Restart location updates with delivery interval (higher frequency)
    if (_state == WebSocketState.connected) {
      _startLocationUpdates();
    }
    
    print('Order picked up - en route to delivery');
  }

  /// Complete order delivery - driver state changes back to available
  void completeDelivery() {
    _setDriverState(DriverState.available);
    _currentOrderId = null;
    
    // Restart location updates with normal interval
    if (_state == WebSocketState.connected) {
      _startLocationUpdates();
    }
    
    print('Delivery completed - driver available');
  }

  /// Attempt to establish WebSocket connection
  void _attemptConnection() async {
    final String? authToken = _prefs.getString('auth_token');
    print('Attempting WebSocket connection with auth token: $authToken');
    if (authToken == null || authToken.isEmpty) {
      print('No auth token found, cannot connect to WebSocket');
      _onConnectionFailed('No auth token found');
      return;
    }
    try {
      print('Attempting WebSocket connection to: $_wsUrl with auth token  ${_prefs.getString('auth_token')}');
      _channel = IOWebSocketChannel.connect(
        Uri.parse(_wsUrl),
        headers: {
          'Authorization': 'Token ${authToken}', // Use auth token from preferences
        },
      );
      
      // Listen for connection events
      _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onConnectionClosed,
      );
      
      // Connection successful
      _reconnectAttempts = 0; // Reset attempts on successful connection
      _manuallyDisconnected = false; // Reset manual disconnect flag on successful connection
      _setState(WebSocketState.connected);
      _startLocationUpdates();
      print('WebSocket connected successfully');
      
    } catch (e) {
      print('WebSocket connection failed: $e');
      _onConnectionFailed('Connection failed: $e');
    }
  }

  /// Handle incoming messages from the server
  void _onMessage(dynamic message) {
    print('Received WebSocket message: $message');
    
    try {
      // Parse the incoming message
      final Map<String, dynamic> messageData;
      if (message is String) {
        messageData = jsonDecode(message);
      } else {
        messageData = message as Map<String, dynamic>;
      }
      
      final messageType = messageData['type'];
      
      switch (messageType) {
        case 'status_confirmation':
          print('Status confirmation received: ${messageData['message']}');
          _setDriverState(DriverState.available);
          break;
          
        case 'order_assign_request':
          print('New order request via WebSocket');
          _setDriverState(DriverState.orderAssignmentRequest);
          _orderController.add(messageData);
          break;
          
        case 'order_ready_for_pickup':
          print('Order ready for pickup message received');
          _prefs.setOrderReadyForPickup(true);
          _setDriverState(DriverState.orderReadyForPickup);
          // _orderController.add(messageData);
          break;
          
        case 'order_status_update':
          print('Order status update received: ${messageData['status']}');
          final status = messageData['status'];
          final orderId = messageData['order_id'];
          
          // Handle different status updates
          switch (status) {
            case 'cancelled':
              print('Order $orderId was cancelled');
              _handleOrderCancellation(messageData);
              break;
            case 'ready':
              print('Order $orderId is ready for pickup');
              _setDriverState(DriverState.orderReadyForPickup);
              _prefs.setOrderReadyForPickup(true);
              _orderController.add({
                'type': 'order_ready_for_pickup',
                'order_id': orderId,
                'status': status,
              });
              break;
            case 'delivered':
              print('Order $orderId was delivered');
              _setDriverState(DriverState.orderDelivered);
              _currentOrderId = null;
              _prefs.clearOrderDetails();
              break;
            default:
              print('Order status update: $status for order $orderId');
              // Forward other status updates to order handler
              _orderController.add({
                'type': 'order_status_update',
                'order_id': orderId,
                'status': status,
                'details': messageData,
              });
          }
          break;
          
        case 'current_order_status':
          print('Current order status received: ${messageData['status']}');
          final orderData = messageData['order_details'];
          final status = messageData['status'];
          String driverStateString = '';
          switch (status) {
            case 'preparing' || 'assigned':
              driverStateString = 'enRoutePickup';
              break;
            case 'ready':
              driverStateString = 'orderReadyForPickup';
              break;
            case 'on_the_way':
              driverStateString = 'enRouteDelivery';
              break;
            case 'delivered':
              driverStateString = 'orderDelivered';
              break;
            default:
              print('Unknown order status: $status');
          }
          
          
          if (orderData != null) {
            // Parse driver state and set it
            final driverState = _parseDriverStateString(driverStateString);
            _setDriverState(driverState);
            _currentOrderId = orderData['order_id']?.toString();
            
            // Send order data to order handler
            _orderController.add({
              'type': 'restore_order',
              'status': status,
              'order_details': orderData,
            });
          } else {
            // No ongoing order, set to available
            _setDriverState(DriverState.available);
            _currentOrderId = null;
          }
          break;
          
        case 'driver_force_offline':
          print('Driver forced offline: ${messageData['reason']}');
          _setDriverState(DriverState.offline);
          _setState(WebSocketState.disconnected);
          _cleanup();
          _errorController.add('Forced offline: ${messageData['reason']}');
          break;
        case 'delivery_confirm_response':
          print('Delivery confirmation response received: ${messageData['message']}');
          if (messageData['response'] == 'accepted') {
            print('Delivery confirmed successfully');
            _setDriverState(DriverState.orderDelivered);
            _prefs.clearOrderDetails();
          } else {
            print('Delivery confirmation failed: ${messageData['error']}');
          }

          break;
          
        default:
          print('Unknown message type: $messageType');
          break;
      }
    } catch (e) {
      print('Error parsing WebSocket message: $e');
    }
  }

  /// Handle WebSocket errors
  void _onError(dynamic error) {
    print('WebSocket error: $error');
    _onConnectionFailed('WebSocket error: $error');
  }

  /// Handle connection closed by server
  void _onConnectionClosed() {
    print('WebSocket connection closed by server');
    
    if (_state == WebSocketState.connected && !_manuallyDisconnected) {
      // Connection was established but lost, and user didn't manually disconnect
      // Try to reconnect
      _setState(WebSocketState.reconnecting);
      _stopLocationUpdates();
      _scheduleReconnect();
    } else if (_manuallyDisconnected) {
      // User manually disconnected, don't try to reconnect
      print('Manual disconnection, not attempting to reconnect');
      _setState(WebSocketState.disconnected);
      _setDriverState(DriverState.offline);
    }
  }

  /// Handle connection failure
  void _onConnectionFailed(String error) {
    _errorController.add(error);
    
    if (_state == WebSocketState.connecting) {
      // Initial connection failed, stop trying
      _setState(WebSocketState.failed);
      _cleanup();
    } else if (_state == WebSocketState.reconnecting) {
      // Reconnection failed, try again
      _scheduleReconnect();
    }
  }

  /// Schedule a reconnection attempt
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    
    // Don't reconnect if user manually disconnected
    if (_manuallyDisconnected) {
      print('Manual disconnection detected, stopping reconnection attempts');
      return;
    }
    
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('Max reconnection attempts ($_maxReconnectAttempts) reached, stopping');
      _setState(WebSocketState.failed);
      _cleanup();
      return;
    }
    
    _reconnectAttempts++;
    print('Scheduling reconnection attempt $_reconnectAttempts of $_maxReconnectAttempts');
    
    _reconnectTimer = Timer(_reconnectDelay, () {
      if (_state == WebSocketState.reconnecting && !_manuallyDisconnected) {
        print('Attempting to reconnect... (attempt $_reconnectAttempts)');
        _attemptConnection();
      }
    });
  }

  /// Start sending periodic location updates
  void _startLocationUpdates() {
    // send intial location
    _sendLocationUpdate();

    _locationTimer?.cancel();
    
    // Use different intervals based on driver state
    Duration interval;
    switch (_driverState) {
      case DriverState.available:
        interval = _availableLocationUpdateInterval;
        break;
      case DriverState.enRoutePickup:
        interval = _enRoutePickupLocationUpdateInterval;
      case DriverState.orderReadyForPickup:
        interval = _enRoutePickupLocationUpdateInterval;
        break;
      case DriverState.enRouteDelivery:
        interval = _enRouteDeliveryLocationUpdateInterval;
        break;
      default:
        // Don't send location updates when offline or on order assignment
        return;
    }
    
    _locationTimer = Timer.periodic(interval, (timer) {
      _sendLocationUpdate();
    });
    
    print('Location updates started with ${interval.inSeconds}s interval (driver state: $_driverState)');
  }

  /// Stop sending location updates
  void _stopLocationUpdates() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  /// Send current location to the server
  void _sendLocationUpdate() async {
    if (_state != WebSocketState.connected) {
      return;
    }
    
    try {
      final position = await _locationService.getCurrentLocation();
      
      // Send location update in the specified format
      final locationData = {
        'type': 'location_update',
        'latitude': position.latitude,
        'longitude': position.longitude,
      };
      
      _sendMessage(locationData);
      
      print('Location update sent: lat=${position.latitude}, lng=${position.longitude} (state: $_driverState)');
      
    } catch (e) {
      print('Failed to get location: $e');
      _errorController.add('Failed to get location: $e');
    }
  }

  /// Send order acceptance message to server
  void sendOrderAccepted(String orderId) {
    final message = {
      'type': 'order_accepted',
      'order_id': orderId,
    };
    _sendMessage(message);
    print('Order accepted message sent: $orderId');
  }

  /// Send order denial message to server
  void sendOrderDenied(String orderId, {String? reason}) {
    final message = {
      'type': 'order_denied',
      'order_id': orderId,
      if (reason != null) 'reason': reason,
    };
    _sendMessage(message);
    print('Order denied message sent: $orderId, reason: $reason');
  }

  /// Send order picked up confirmation to server
  void sendOrderPickedUp(String orderId) {
    final message = {
      'type': 'order_picked_up_confirmation',
      'order_id': orderId,
    };
    _sendMessage(message);
    print('Order picked up confirmation sent: $orderId');
  }

  /// Send order delivered confirmation to server
  void sendOrderDelivered(String orderId) {
    final message = {
      'type': 'order_delivered_confirmation',
      'order_id': orderId,
    };
    _sendMessage(message);
    print('Order delivered confirmation sent: $orderId');
  }

  /// Send acknowledgment of order cancellation
  void sendOrderCancellationAck(String orderId) {
    final message = {
      'type': 'order_cancellation_acknowledged',
      'order_id': orderId,
    };
    _sendMessage(message);
    print('Order cancellation acknowledged: $orderId');
  }

  /// Handle order cancellation from server
  void _handleOrderCancellation(Map<String, dynamic> data) {
    try {
      final orderId = data['order_id'];
      final reason = data['reason'] ?? 'Order was cancelled';
      
      print('Order $orderId cancelled: $reason');
      
      // Reset driver state to available
      _setDriverState(DriverState.available);
      
      // Clear current order ID if it matches
      if (_currentOrderId == orderId) {
        _currentOrderId = null;
      }
      
      // Clear stored order data
      _prefs.clearOrderDetails();
      _prefs.setDriverState('available');
      
      // Restart location updates with available interval
      if (_state == WebSocketState.connected) {
        _startLocationUpdates();
      }
      
      // Send acknowledgment to server
      sendOrderCancellationAck(orderId);
      
      // Emit cancellation notification through order stream
      _orderController.add({
        'type': 'order_cancelled',
        'order_id': orderId,
        'reason': reason,
      });
      
    } catch (e) {
      print('Error handling order cancellation: $e');
    }
  }

  /// Request current order status from server
  void requestCurrentOrderStatus() {
    final message = {
      'type': 'get_current_order_status',
    };
    _sendMessage(message);
    print('Requesting current order status from server');
  }

  // Send order picked up confirmation through WebSocket
  void sendOrderPickedUpConfirmation(String orderId) {
    final message = {
      'type': 'order_picked_up_confirmation',
      'order_id': orderId,
    };
    _sendMessage(message);
    print('Order picked up confirmation sent: $orderId');
  }

  // send order delivered confirmation through WebSocket
  void sendOrderDeliveredConfirmation(String orderId, String code) {
    final message = {
      'type': 'order_delivered_confirmation',
      'order_id': orderId,
      'completion_code': code,
    };
    _sendMessage(message);
    print('Order delivered confirmation sent: $orderId');
  }

  /// Send a message through the WebSocket
  void _sendMessage(Map<String, dynamic> message) {
    if (_channel != null && _state == WebSocketState.connected) {
      try {
        _channel!.sink.add(jsonEncode(message));
      } catch (e) {
        print('Failed to send message: $e');
        _onError(e);
      }
    }
  }

  /// Update the current state and notify listeners
  void _setState(WebSocketState newState) {
    if (_state != newState) {
      _state = newState;
      _stateController.add(_state);
      print('WebSocket state changed to: $_state');
    }
  }

  /// Update the current driver state and notify listeners
  void _setDriverState(DriverState newState) {
    print('Setting driver state to: $newState, current state: $_driverState');
    if (_driverState != newState) {
      _driverState = newState;
      _driverStateController.add(_driverState);
      print('Driver state changed to: $_driverState');
    }
  }

  /// Parse driver state string to enum
  DriverState _parseDriverStateString(String stateString) {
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
      default:
        return DriverState.available;
    }
  }

  /// Set driver to available state
  void setAvailable() {
    _setDriverState(DriverState.available);
    _currentOrderId = null;
    _prefs.setOrderReadyForPickup(false);
    
    // Start location updates with available interval
    if (_state == WebSocketState.connected) {
      _startLocationUpdates();
    }
    
    print('Driver set to available');
  }

  /// Restore driver state from persistent storage
  Future<void> restoreDriverState(DriverState state, String orderId) async {
    print('Restoring driver state to: $state for order: $orderId');
    
    // Set the driver state
    _setDriverState(state);
    _currentOrderId = orderId;
    
    // If we're in an active order state, ensure we connect and start location tracking
    if (state == DriverState.enRoutePickup || 
        state == DriverState.orderReadyForPickup ||
        state == DriverState.enRouteDelivery) {
      // Force connection for active orders
      _internalConnect();
      
      // Start location updates with the appropriate interval
      if (_state == WebSocketState.connected) {
        _startLocationUpdates();
      }
      
      print('Restored active order state: $state');
    } else if (state == DriverState.available) {
      // For available state, try to connect but don't force it
      if (_state == WebSocketState.disconnected) {
        connect();
      }
    }
  }

  /// Mark order as picked up (transition from orderReadyForPickup to enRouteDelivery)
  void markOrderAsPickedUp() {
    if (_driverState == DriverState.orderReadyForPickup) {
      _setDriverState(DriverState.enRouteDelivery);
      sendOrderPickedUpConfirmation(_currentOrderId!);
      print('Order marked as picked up, transitioning to enRouteDelivery');
    } else if (_driverState == DriverState.enRoutePickup) {
      print('Cannot mark order as picked up - order not ready yet');
      throw Exception('Order is not ready for pickup yet');
    } else {
      print('Cannot mark order as picked up - invalid state: $_driverState');
      throw Exception('Invalid state for pickup: $_driverState');
    }
  }

  /// Clean up resources
  void _cleanup() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    
    _stopLocationUpdates();
    
    // Reset reconnect attempts
    _reconnectAttempts = 0;
    
    if (_channel != null) {
      try {
        _channel!.sink.close();
      } catch (e) {
        print('Error closing WebSocket: $e');
      }
      _channel = null;
    }
  }

  /// Check if the WebSocket is connected and ready to send data
  bool get isConnected => _state == WebSocketState.connected;

  /// Dispose of the service and clean up resources
  void dispose() {
    _cleanup();
    _stateController.close();
    _errorController.close();
    _orderController.close();
    _driverStateController.close();
  }

  /// Force disconnect - used for app shutdown or emergencies
  /// This bypasses the delivery mode protection
  void forceDisconnect() {
    _setDriverState(DriverState.offline);
    _currentOrderId = null;
    _setState(WebSocketState.disconnected);
    _cleanup();
  }
  
  /// Handle app going to background
  void onAppBackground() {
    // WebSocket should remain connected for location updates
    print('App backgrounded - WebSocket maintaining connection');
    // Note: Actual background location requires platform-specific setup
  }
  
  /// Handle app coming to foreground
  void onAppForeground() {
    // If connection was lost while in background, try to reconnect
    if (_state == WebSocketState.disconnected || _state == WebSocketState.failed) {
      print('App foregrounded - attempting to reconnect WebSocket');
      _internalConnect();
    }
  }
  
  /// Enable/disable background location updates
  /// When enabled, location updates continue even when app is in background
  void setBackgroundLocationEnabled(bool enabled) {
    // Note: For proper background execution on mobile:
    // 1. iOS: Need to add location background mode in Info.plist
    // 2. Android: Need to add FOREGROUND_SERVICE permission and create a foreground service
    // 3. Both platforms: Request location "always" permission instead of "when in use"
    
    if (enabled) {
      print('Background location updates enabled');
      // Location updates will continue via the periodic timer
      // The WebSocket connection should also persist in background
    } else {
      print('Background location updates disabled');
      // Location updates will pause when app goes to background
    }
  }
}