import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'location_service.dart';
import 'shared_preferences_service.dart';
import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';

/// WebSocket connection states
enum WebSocketState {
  disconnected,  // Initial state or manually disconnected
  connecting,    // Attempting to connect
  connected,     // Successfully connected and ready to send data
  reconnecting,  // Connection lost, attempting to reconnect
  failed,        // Connection failed and won't retry
}

/// Driver status based on new communication flow
enum DriverStatus {
  offline,      // Driver is not available for deliveries (OFFLINE)
  available,    // Driver is online and ready to receive orders (AVAILABLE)
  onAssignment, // Driver is currently assigned to an order (ON_ORDER_ASSIGN)
}

/// New WebSocket service implementing the overhauled communication flow
/// 
/// PHASE 1: Initial Connection & Status Check
/// - Establishes connection with auth token
/// - Server checks driver's last known state
/// - Restores ongoing deliveries or sets to AVAILABLE
/// 
/// PHASE 2: Order Assignment Cycle
/// - Receives ORDER_ASSIGNMENT_REQUEST messages
/// - Handles accept/reject with proper acknowledgments
/// - Manages order timeouts
/// 
/// PHASE 3: En Route to Restaurant & Pickup
/// - Tracks location during pickup phase
/// - Handles ORDER_READY_FOR_PICKUP notifications
/// - Manages pickup confirmations
/// 
/// PHASE 4: En Route to Customer & Delivery
/// - High-frequency location updates during delivery
/// - Handles delivery completion with confirmation codes
/// - Returns driver to AVAILABLE status
class WsService {
  static final WsService _instance = WsService._internal();
  factory WsService() => _instance;
  // Isolate state
  bool _isBackground = false;
  
  // WebSocket connection
  WebSocketChannel? _channel;
  
  // Services
  final LocationService _locationService = LocationService();
  final SharedPreferencesService _prefs = SharedPreferencesService();
  
  // Timers
  Timer? _reconnectTimer;
  Timer? _locationTimer;
  Timer? _assignmentTimeoutTimer;
  
  // Configuration - Updated intervals based on new flow
  final String _wsUrl = 'ws://${globals.host}/ws/driver/';
  final Duration _reconnectDelay = const Duration(seconds: 5);
  final Duration _availableLocationInterval = const Duration(seconds: 60);    // When available (every 60 seconds)
  final Duration _assignedLocationInterval = const Duration(seconds: 10);     // When assigned but not picked up (every 10 seconds)
  final Duration _deliveryLocationInterval = const Duration(seconds: 5);      // During delivery (every 5 seconds)
  final int _maxReconnectAttempts = 5;
  
  // Connection state tracking
  int _reconnectAttempts = 0;
  bool _manuallyDisconnected = false;
  
  // Driver state management - Updated for new flow
  DriverStatus _driverStatus = DriverStatus.offline;
  CurrentAssignment? _currentAssignment;
  String? _userId; // Store driver ID from preferences
  
  // State management
  WebSocketState _state = WebSocketState.disconnected;
  
  // Message ID tracking for request-response pattern
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};
  int _messageIdCounter = 0;
  
  // State notifications - Updated streams
  final StreamController<WebSocketState> _stateController = 
      StreamController<WebSocketState>.broadcast();
  Stream<WebSocketState> get stateStream => _stateController.stream;
  
  final StreamController<String> _errorController = 
      StreamController<String>.broadcast();
  Stream<String> get errorStream => _errorController.stream;

  final StreamController<DriverStatus> _driverStatusController = 
      StreamController<DriverStatus>.broadcast();
  Stream<DriverStatus> get driverStatusStream => _driverStatusController.stream;

  final StreamController<CurrentAssignment?> _assignmentController = 
      StreamController<CurrentAssignment?>.broadcast();
  Stream<CurrentAssignment?> get assignmentStream => _assignmentController.stream;

  final StreamController<OrderAssignmentRequest> _orderAssignmentController = 
      StreamController<OrderAssignmentRequest>.broadcast();
  Stream<OrderAssignmentRequest> get orderAssignmentStream => _orderAssignmentController.stream;

  final StreamController<Map<String, dynamic>> _notificationController = 
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get notificationStream => _notificationController.stream;

  WsService._internal() {
    // Listen for background service events in the foreground
    _setupBackgroundListeners();
  }

  void setIsBackground(bool value) {
    _isBackground = value;
    print('[NEW_WS] Service set as background: $value');
  }

  void _setupBackgroundListeners() {
    final service = FlutterBackgroundService();
    
    service.on('onStateChanged').listen((event) {
      if (!_isBackground && event != null) {
        final stateIndex = event['state'] as int;
        _state = WebSocketState.values[stateIndex];
        _stateController.add(_state);
      }
    });

    service.on('onDriverStatusChanged').listen((event) {
      if (!_isBackground && event != null) {
        final statusIndex = event['status'] as int;
        _driverStatus = DriverStatus.values[statusIndex];
        _driverStatusController.add(_driverStatus);
      }
    });

    service.on('onAssignmentChanged').listen((event) {
      if (!_isBackground) {
        if (event == null) {
          _currentAssignment = null;
        } else {
          _currentAssignment = CurrentAssignment.fromJson(event);
        }
        _assignmentController.add(_currentAssignment);
      }
    });

    service.on('onOrderAssignmentRequest').listen((event) {
      if (!_isBackground && event != null) {
        _orderAssignmentController.add(OrderAssignmentRequest.fromJson(event));
      }
    });

    service.on('onNotification').listen((event) {
      if (!_isBackground && event != null) {
        _notificationController.add(event);
      }
    });

    service.on('onError').listen((event) {
      if (!_isBackground && event != null) {
        _errorController.add(event['error'].toString());
      }
    });
  }

  // Getters
  DriverStatus get driverStatus => _driverStatus;
  CurrentAssignment? get currentAssignment => _currentAssignment;
  WebSocketState get currentState => _state;
  bool get isConnected => _state == WebSocketState.connected;
  bool get isConnecting => _state == WebSocketState.connecting;
  bool get isReconnecting => _state == WebSocketState.reconnecting;
  bool get hasFailedPermanently => _state == WebSocketState.failed;
  bool get isOnAssignment => _driverStatus == DriverStatus.onAssignment;
  bool get isAvailable => _driverStatus == DriverStatus.available;
  bool get isOffline => _driverStatus == DriverStatus.offline;
  int get reconnectAttempts => _reconnectAttempts;
  int get maxReconnectAttempts => _maxReconnectAttempts;

  /// PHASE 1: Initial Connection & Status Check
  /// Start the WebSocket connection and handle driver state restoration
  Future<void> connect() async {
    print('[NEW_WS] Starting connection process (isBackground: $_isBackground)...');
    
    if (!_isBackground) {
      // If in foreground, just signal the background service to start
      final service = FlutterBackgroundService();
      final isRunning = await service.isRunning();
      if (!isRunning) {
        await service.startService();
      }
      service.invoke('startService');
      return;
    }

    if (_state == WebSocketState.connecting || _state == WebSocketState.connected) {
      print('[NEW_WS] Already connecting or connected, skipping');
      return;
    }

    // Get user ID from preferences
    _userId = _prefs.getString('user_id');
    if (_userId == null) {
      _errorController.add('No user ID found in preferences');
      return;
    }
    
    _manuallyDisconnected = false;
    
    // Only reset reconnect attempts if this is a fresh manual connection
    if (_state == WebSocketState.disconnected || _state == WebSocketState.failed) {
      _reconnectAttempts = 0;
    }
    
    _setState(WebSocketState.connecting);
    
    await _attemptConnection();
  }

  /// Disconnect from WebSocket (only if not on assignment)
  void disconnect() {
    print('[NEW_WS] Disconnect requested');
    
    if (_driverStatus == DriverStatus.onAssignment) {
      print('[NEW_WS] Cannot disconnect during active assignment');
      _errorController.add('Cannot disconnect during active delivery');
      return;
    }
    
    _manuallyDisconnected = true;
    _setDriverStatus(DriverStatus.offline);
    _setState(WebSocketState.disconnected);
    _cleanup();
  }

  /// Force disconnect (emergency use only)
  void forceDisconnect() {
    print('[NEW_WS] Force disconnecting...');
    _manuallyDisconnected = true;
    _setDriverStatus(DriverStatus.offline);
    _setState(WebSocketState.disconnected);
    _cleanup();
  }

  /// Stop all reconnection attempts (useful for debugging or when network is definitely down)
  void stopReconnection() {
    print('[NEW_WS] Stopping all reconnection attempts');
    _manuallyDisconnected = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (_state == WebSocketState.reconnecting || _state == WebSocketState.connecting) {
      _setState(WebSocketState.failed);
    }
  }

  /// Attempt to establish WebSocket connection
  Future<void> _attemptConnection() async {
    final String? authToken = _prefs.getString('auth_token');
    
    if (authToken == null || authToken.isEmpty) {
      print('[NEW_WS] No auth token found');
      _onConnectionFailed('No authentication token found');
      return;
    }
    
    try {
      print('[NEW_WS] Attempting connection to: $_wsUrl');
      print('[NEW_WS] Using auth token: ${authToken.substring(0, 10)}...');
      
      _channel = IOWebSocketChannel.connect(
        Uri.parse(_wsUrl),
        headers: {
          'Authorization': 'Token $authToken',
        },
      );
      
      // Listen for connection events
      _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onConnectionClosed,
      );
      
      // Connection successful - only reset counter after successful connection
      _setState(WebSocketState.connected);
      print('[NEW_WS] WebSocket connected successfully');
      _reconnectAttempts = 0; // Reset only after successful connection
      
      // Phase 1: Server will immediately send driver state restoration
      // No need to send anything - server handles this automatically
      
    } on WebSocketChannelException catch (e) {
      print('[NEW_WS] WebSocketChannelException: $e');
      _onConnectionFailed('WebSocket connection error: ${e.message ?? e.toString()}');
    } catch (e) {
      print('[NEW_WS] Connection failed: $e');
      _onConnectionFailed('Connection failed: $e');
    }
  }

  /// Handle incoming WebSocket messages - Updated for new message types
  void _onMessage(dynamic message) {
    print('[NEW_WS] Received message: $message');
    
    try {
      final Map<String, dynamic> messageData;
      if (message is String) {
        messageData = jsonDecode(message);
      } else {
        messageData = message as Map<String, dynamic>;
      }
      
      final messageType = messageData['messageType'];
      final payload = messageData['payload'] ?? {};
      
      switch (messageType) {
        case 'DRIVER_STATUS_RESTORE':
          _handleDriverStatusRestore(messageData);
          break;
          
        case 'DRIVER_STATUS_UPDATE':
          _handleDriverStatusUpdate(payload);
          break;
          
        case 'ORDER_ASSIGNMENT_REQUEST':
          _handleOrderAssignmentRequest(payload);
          break;
          
        case 'ORDER_ACCEPTED_DETAILS':
          _handleOrderAcceptedDetails(payload);
          break;
          
        case 'ORDER_READY_FOR_PICKUP':
          _handleOrderReadyForPickup(payload);
          break;
          
        case 'PONG':
          _handlePong(messageData);
          break;
          
        case 'ACK_SUCCESS':
          _handleAckSuccess(messageData);
          break;
          
        case 'ACK_ERROR':
          _handleAckError(messageData);
          break;
          
        case 'DRIVER_FORCE_OFFLINE':
          _handleDriverForceOffline(payload);
          break;
          
        default:
          print('[NEW_WS] Unknown message type: $messageType');
          break;
      }
    } catch (e) {
      print('[NEW_WS] Error parsing message: $e');
      _errorController.add('Failed to parse server message: $e');
    }
  }

  /// PHASE 1: Handle driver status restoration from server
  void _handleDriverStatusRestore(Map<String, dynamic> messageData) {
    print('[NEW_WS] Handling driver status restore: $messageData');

    try {
      final String status = messageData['status'] ?? 'AVAILABLE';
      final Map<String, dynamic>? assignmentData = messageData['payload'];

      if (status == 'ON_ORDER_ASSIGNMENT' && assignmentData != null) {
        // add phase to assignment data from messageData
        assignmentData['phase'] = messageData['phase'];
        // Restore ongoing assignment
        _currentAssignment = CurrentAssignment.fromJson(assignmentData);
        _setDriverStatus(DriverStatus.onAssignment);
        // Store assignment in preferences for persistence
        _prefs.setJson('current_assignment', _currentAssignment!.toJson());
        
        // Start appropriate location updates based on phase
        _startLocationUpdates();
        
        // Notify UI about restored assignment
        _assignmentController.add(_currentAssignment);
        
        print('[NEW_WS] Restored assignment: ${_currentAssignment!.orderId}, phase: ${_currentAssignment!.phase}');
        
      } else {
        // No ongoing assignment - driver is available
        _currentAssignment = null;
        _setDriverStatus(DriverStatus.available);
        _prefs.remove('current_assignment');
        _startLocationUpdates();
        
        print('[NEW_WS] Driver restored to AVAILABLE status');
      }

      if (_isBackground) {
        FlutterBackgroundService().invoke('onAssignmentChanged', _currentAssignment?.toJson());
      }
      
    } catch (e) {
      print('[NEW_WS] Error handling state restore: $e');
      _errorController.add('Failed to restore driver state: $e');
    }
  }

  /// Handle driver status updates from server
  void _handleDriverStatusUpdate(Map<String, dynamic> payload) {
    print('[NEW_WS] Handling driver status update: $payload');
    
    try {
      final String status = payload['status'];
      
      switch (status) {
        case 'AVAILABLE':
          _currentAssignment = null;
          _setDriverStatus(DriverStatus.available);
          _prefs.remove('current_assignment');
          _startLocationUpdates();
          break;
          
        case 'ON_ORDER_ASSIGN': // Updated to match schema
          _setDriverStatus(DriverStatus.onAssignment);
          _startLocationUpdates();
          break;
          
        case 'OFFLINE':
          _setDriverStatus(DriverStatus.offline);
          _stopLocationUpdates();
          break;
      }
      
    } catch (e) {
      print('[NEW_WS] Error handling status update: $e');
      _errorController.add('Failed to handle status update: $e');
    }
  }

  /// PHASE 2: Handle order assignment request
  void _handleOrderAssignmentRequest(Map<String, dynamic> payload) {
    print('[NEW_WS] Handling order assignment request: $payload');
    
    try {
      // Parse order assignment request
      final orderRequest = OrderAssignmentRequest.fromJson(payload);
      print('${orderRequest.orderId}');
      print(orderRequest.restaurantName);
      print(orderRequest.restaurantPhone);
      print(orderRequest);
      // Forward to UI for display
      _orderAssignmentController.add(orderRequest);
      
      if (_isBackground) {
        FlutterBackgroundService().invoke('onOrderAssignmentRequest', orderRequest.toJson());
      }

      print('[NEW_WS] Order assignment request forwarded to UI: ${orderRequest.orderId}');
      
    } catch (e) {
      print('[NEW_WS] Error handling assignment request: $e');
      _errorController.add('Failed to handle order assignment: $e');
    }
  }

  /// PHASE 2: Handle order accepted details with assignment information
  void _handleOrderAcceptedDetails(Map<String, dynamic> payload) {
    print('[NEW_WS] Handling order accepted details: $payload');
    
    try {
      // Create new assignment from server data (server sends complete order data again)
      _currentAssignment = CurrentAssignment.fromJson(payload);
      
      // Store assignment in preferences for persistence
      _prefs.setJson('current_assignment', _currentAssignment!.toJson());
      
      // Notify UI about new assignment
      _assignmentController.add(_currentAssignment);
      
      if (_isBackground) {
        FlutterBackgroundService().invoke('onAssignmentChanged', _currentAssignment?.toJson());
      }

      print('[NEW_WS] Assignment created from ORDER_ACCEPTED_DETAILS: ${_currentAssignment!.orderId}, phase: ${_currentAssignment!.phase}');
      
    } catch (e) {
      print('[NEW_WS] Error handling order accepted details: $e');
      _errorController.add('Failed to handle order acceptance: $e');
    }
  }

  /// PHASE 3: Handle order ready for pickup notification
  void _handleOrderReadyForPickup(Map<String, dynamic> payload) {
    print('[NEW_WS] Order ready for pickup: $payload');
    
    try {
      final String orderId = payload['orderId'] ?? '';
      
      if (_currentAssignment?.orderId == orderId) {
        // Update assignment phase to ready for pickup
        _currentAssignment = _currentAssignment!.copyWith(
          phase: AssignmentPhase.readyForPickup,
        );
        
        _prefs.setJson('current_assignment', _currentAssignment!.toJson());
        _assignmentController.add(_currentAssignment);
        
        // Send notification to UI
        _notificationController.add({
          'type': 'ORDER_READY',
          'message': 'Order $orderId is ready for pickup',
          'orderId': orderId,
        });
        
        print('[NEW_WS] Assignment updated to ready for pickup');
      }
      
    } catch (e) {
      print('[NEW_WS] Error handling ready for pickup: $e');
    }
  }

  /// Handle acknowledgment success responses
  void _handleAckSuccess(Map<String, dynamic> messageData) {
    print('[NEW_WS] Received ACK_SUCCESS: $messageData');
    
    final String? requestId = messageData['payload']?['originalRequestId'];
    final String message = messageData['payload']?['message'] ?? 'Success';
    
    if (requestId != null && _pendingRequests.containsKey(requestId)) {
      _pendingRequests[requestId]!.complete(messageData);
      _pendingRequests.remove(requestId);
    }
    
    // Send success notification to UI
    final notification = {
      'type': 'SUCCESS',
      'message': message,
    };
    _notificationController.add(notification);

    if (_isBackground) {
      FlutterBackgroundService().invoke('onNotification', notification);
    }
  }

  /// Handle acknowledgment error responses
  void _handleAckError(Map<String, dynamic> messageData) {
    print('[NEW_WS] Received ACK_ERROR: $messageData');
    
    final String? requestId = messageData['payload']?['originalRequestId'];
    final String error = messageData['payload']?['error'] ?? 'Unknown error';
    
    if (requestId != null && _pendingRequests.containsKey(requestId)) {
      _pendingRequests[requestId]!.completeError(Exception(error));
      _pendingRequests.remove(requestId);
    }
    
    // Send error notification to UI
    _errorController.add(error);

    if (_isBackground) {
      FlutterBackgroundService().invoke('onError', {'error': error});
    }
  }

  /// Handle driver force offline
  void _handleDriverForceOffline(Map<String, dynamic> payload) {
    print('[NEW_WS] Driver forced offline: $payload');
    
    final String reason = payload['reason'] ?? 'Unknown reason';
    
    _setDriverStatus(DriverStatus.offline);
    _currentAssignment = null;
    _prefs.remove('current_assignment');
    _setState(WebSocketState.disconnected);
    _cleanup();
    
    _errorController.add('Forced offline: $reason');
  }

  /// Handle pong response to ping
  void _handlePong(Map<String, dynamic> messageData) {
    print('[NEW_WS] Received pong response - connection is healthy');
    // Connection is confirmed working, reset reconnect attempts
    _reconnectAttempts = 0;
  }

  /// PHASE 2: Accept an order assignment
  Future<void> acceptOrder(String orderId) async {
    print('[NEW_WS] Accepting order: $orderId (isBackground: $_isBackground)');
    
    if (!_isBackground) {
      FlutterBackgroundService().invoke('acceptOrder', {'orderId': orderId});
      return;
    }
    
    try {
      final requestId = _generateRequestId();
      
      final message = {
        'messageType': 'DRIVER_ACCEPT_ORDER',
        'payload': {
          'driverId': _userId,
          'orderId': orderId,
        },
        'requestId': requestId,
      };
      
      // Cancel assignment timeout
      _assignmentTimeoutTimer?.cancel();
      
      // Send message and wait for acknowledgment
      final response = await _sendRequestMessage(message, requestId);
      
      print('[NEW_WS] Order accepted successfully: $response');
      
    } catch (e) {
      print('[NEW_WS] Failed to accept order: $e');
      _errorController.add('Failed to accept order: $e');
      rethrow;
    }
  }

  /// PHASE 2: Reject an order assignment
  Future<void> rejectOrder(String orderId, {String? reason}) async {
    print('[NEW_WS] Rejecting order: $orderId, reason: $reason (isBackground: $_isBackground)');
    
    if (!_isBackground) {
      FlutterBackgroundService().invoke('rejectOrder', {'orderId': orderId, 'reason': reason});
      return;
    }
    
    try {
      final requestId = _generateRequestId();
      
      final message = {
        'messageType': 'DRIVER_REJECT_ORDER',
        'payload': {
          'driverId': _userId,
          'orderId': orderId,
          if (reason != null) 'reason': reason,
        },
        'requestId': requestId,
      };
      
      // Cancel assignment timeout
      _assignmentTimeoutTimer?.cancel();
      
      // Send message and wait for acknowledgment
      final response = await _sendRequestMessage(message, requestId);
      
      print('[NEW_WS] Order rejected successfully: $response');
      
    } catch (e) {
      print('[NEW_WS] Failed to reject order: $e');
      _errorController.add('Failed to reject order: $e');
      rethrow;
    }
  }

  /// PHASE 3: Confirm order pickup
  Future<void> confirmOrderPickup(String orderId) async {
    print('[NEW_WS] Confirming order pickup: $orderId (isBackground: $_isBackground)');
    
    if (!_isBackground) {
      FlutterBackgroundService().invoke('confirmOrderPickup', {'orderId': orderId});
      return;
    }
    
    try {
      final requestId = _generateRequestId();
      
      final message = {
        'messageType': 'DRIVER_ORDER_PICKUP',
        'payload': {
          'driverId': _userId,
          'orderId': orderId,
        },
        'requestId': requestId,
      };
      
      // Send message and wait for acknowledgment
      final response = await _sendRequestMessage(message, requestId);
      
      // Update local assignment phase
      if (_currentAssignment?.orderId == orderId) {
        _currentAssignment = _currentAssignment!.copyWith(
          phase: AssignmentPhase.enRouteDelivery,
        );
        
        _prefs.setJson('current_assignment', _currentAssignment!.toJson());
        _assignmentController.add(_currentAssignment);
        _startLocationUpdates(); // Restart with delivery interval
      }
      
      print('[NEW_WS] Order pickup confirmed successfully: $response');
      
    } catch (e) {
      print('[NEW_WS] Failed to confirm pickup: $e');
      _errorController.add('Failed to confirm pickup: $e');
      rethrow;
    }
  }

  /// PHASE 4: Complete delivery
  Future<void> completeDelivery(String orderId, String confirmationCode) async {
    print('[NEW_WS] Completing delivery: $orderId, code: $confirmationCode (isBackground: $_isBackground)');
    
    if (!_isBackground) {
      FlutterBackgroundService().invoke('completeDelivery', {'orderId': orderId, 'confirmationCode': confirmationCode});
      return;
    }
    
    try {
      final requestId = _generateRequestId();
      
      final message = {
        'messageType': 'DRIVER_DELIVERY_COMPLETE',
        'payload': {
          'driverId': _userId,
          'orderId': orderId,
          'confirmationCode': confirmationCode,
        },
        'requestId': requestId,
      };
      
      // Send message and wait for acknowledgment
      final response = await _sendRequestMessage(message, requestId);
      
      // Reset driver to available status
      _currentAssignment = null;
      _setDriverStatus(DriverStatus.available);
      _prefs.remove('current_assignment');
      _assignmentController.add(null);
      _startLocationUpdates(); // Restart with available interval
      
      print('[NEW_WS] Delivery completed successfully: $response');
      
    } catch (e) {
      print('[NEW_WS] Failed to complete delivery: $e');
      _errorController.add('Failed to complete delivery: $e');
      rethrow;
    }
  }

  /// Manually update driver status (AVAILABLE or OFFLINE)
  Future<void> updateDriverStatus(DriverStatus status) async {
    print('[NEW_WS] Manually updating driver status to: $status (isBackground: $_isBackground)');

    if (status == DriverStatus.onAssignment) {
      throw Exception('Cannot manually set status to onAssignment');
    }

    if (!_isBackground) {
      FlutterBackgroundService().invoke('updateDriverStatus', {'status': status.index});
      return;
    }

    try {
      final requestId = _generateRequestId();
      final statusString = status == DriverStatus.available ? 'AVAILABLE' : 'OFFLINE';

      final message = {
        'messageType': 'DRIVER_STATUS_UPDATE',
        'payload': {
          'status': statusString,
          'driverId': _userId,
        },
        'requestId': requestId,
      };

      // Send message and wait for acknowledgment
      final response = await _sendRequestMessage(message, requestId);
      
      print('[NEW_WS] Driver status updated successfully on server: $response');
      
      // Local state update happens when server sends back DRIVER_STATUS_UPDATE confirmation
      
    } catch (e) {
      print('[NEW_WS] Failed to update driver status: $e');
      _errorController.add('Failed to update driver status: $e');
      rethrow;
    }
  }

  /// Send location updates based on driver status and assignment phase
  void _startLocationUpdates() {
    _stopLocationUpdates();
    
    Duration interval;
    
    if (_driverStatus == DriverStatus.available) {
      interval = _availableLocationInterval; // 60 seconds
    } else if (_driverStatus == DriverStatus.onAssignment) {
      switch (_currentAssignment?.phase) {
        case AssignmentPhase.assigned:
        case AssignmentPhase.enRoutePickup:
        case AssignmentPhase.readyForPickup:
          interval = _assignedLocationInterval; // 10 seconds
          break;
        case AssignmentPhase.enRouteDelivery:
          interval = _deliveryLocationInterval; // 5 seconds
          break;
        case AssignmentPhase.delivered:
        case null:
          interval = _availableLocationInterval; // 60 seconds
          break;
      }
    } else {
      // Offline - no location updates
      return;
    }
    
    // Send initial location update
    _sendLocationUpdate();
    
    // Start periodic updates
    _locationTimer = Timer.periodic(interval, (timer) {
      _sendLocationUpdate();
    });
    
    print('[NEW_WS] Location updates started with ${interval.inSeconds}s interval (status: $_driverStatus, phase: ${_currentAssignment?.phase})');
  }

  /// Stop location updates
  void _stopLocationUpdates() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  /// Send current location to server
  Future<void> _sendLocationUpdate() async {
    if (_state != WebSocketState.connected) {
      return;
    }
    
    try {
      final position = await _locationService.getCurrentLocation();
      
      final requestId = _generateRequestId();
      final message = {
        'messageType': 'DRIVER_LOCATION_UPDATE',
        'payload': {
          'latitude': position.latitude,
          'longitude': position.longitude,
        },
        'requestId': requestId,
      };
      
      _sendMessage(message);
      
      print('[NEW_WS] Location update sent: lat=${position.latitude}, lng=${position.longitude}');
      
    } catch (e) {
      print('[NEW_WS] Failed to get/send location: $e');
    }
  }

  /// Send a message and wait for acknowledgment
  Future<Map<String, dynamic>> _sendRequestMessage(Map<String, dynamic> message, String requestId) async {
    if (_state != WebSocketState.connected) {
      throw Exception('WebSocket not connected');
    }
    
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[requestId] = completer;
    
    // Set up timeout for the request
    Timer(const Duration(seconds: 10), () {
      if (_pendingRequests.containsKey(requestId)) {
        _pendingRequests.remove(requestId);
        if (!completer.isCompleted) {
          completer.completeError(Exception('Request timeout'));
        }
      }
    });
    
    _sendMessage(message);
    
    return completer.future;
  }

  /// Send a message through WebSocket
  void _sendMessage(Map<String, dynamic> message) {
    if (_channel != null && _state == WebSocketState.connected) {
      try {
        final jsonMessage = jsonEncode(message);
        _channel!.sink.add(jsonMessage);
        print('[NEW_WS] Message sent: ${message['messageType']}');
      } catch (e) {
        print('[NEW_WS] Failed to send message: $e');
        _onError(e);
      }
    } else {
      print('[NEW_WS] Cannot send message - WebSocket not connected');
    }
  }

  /// Generate unique request ID
  String _generateRequestId() {
    return '${_userId}_${++_messageIdCounter}_${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Check if an error is recoverable (should attempt reconnection)
  bool _isRecoverableError(dynamic error) {
    if (error is WebSocketChannelException) {
      // Network errors are usually recoverable
      final message = error.message?.toLowerCase() ?? '';
      return message.contains('network') || 
             message.contains('connection') ||
             message.contains('timeout') ||
             message.contains('unreachable');
    }
    
    // Generic errors might be recoverable
    final errorString = error.toString().toLowerCase();
    return errorString.contains('connection') ||
           errorString.contains('network') ||
           errorString.contains('timeout');
  }

  /// Handle WebSocket errors
  void _onError(dynamic error) {
    print('[NEW_WS] WebSocket error: $error');
    
    if (error is WebSocketChannelException) {
      print('[NEW_WS] WebSocketChannelException details: ${error.message}');
      
      if (_isRecoverableError(error)) {
        _onConnectionFailed('WebSocket channel error (will retry): ${error.message ?? error.toString()}');
      } else {
        // Non-recoverable error - don't retry
        print('[NEW_WS] Non-recoverable WebSocket error, stopping reconnection');
        _setState(WebSocketState.failed);
        _cleanup();
        _errorController.add('WebSocket channel error (fatal): ${error.message ?? error.toString()}');
      }
    } else {
      _onConnectionFailed('WebSocket error: $error');
    }
  }

  /// Handle connection closed by server
  void _onConnectionClosed() {
    print('[NEW_WS] WebSocket connection closed by server');
    
    if (_state == WebSocketState.connected && !_manuallyDisconnected) {
      // Connection was lost unexpectedly - try to reconnect
      _setState(WebSocketState.reconnecting);
      _stopLocationUpdates();
      _scheduleReconnect();
    } else if (_manuallyDisconnected) {
      // User disconnected manually
      print('[NEW_WS] Manual disconnection - not attempting to reconnect');
      _setState(WebSocketState.disconnected);
    }
  }

  /// Handle connection failure
  void _onConnectionFailed(String error) {
    _errorController.add(error);
    
    if (_state == WebSocketState.connecting) {
      // Initial connection failed - schedule reconnection attempt
      _setState(WebSocketState.reconnecting);
      _scheduleReconnect();
    } else if (_state == WebSocketState.reconnecting) {
      // Reconnection failed - schedule another attempt
      _scheduleReconnect();
    } else {
      // Connection failed in other states - stop trying
      _setState(WebSocketState.failed);
      _cleanup();
    }
  }

  /// Schedule reconnection attempt
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    
    if (_manuallyDisconnected) {
      print('[NEW_WS] Manual disconnection detected - stopping reconnection');
      return;
    }
    
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('[NEW_WS] Max reconnection attempts ($_maxReconnectAttempts) reached - giving up');
      _setState(WebSocketState.failed);
      _cleanup();
      _errorController.add('Max reconnection attempts reached. Please check your internet connection and try connecting manually.');
      return;
    }
    
    _reconnectAttempts++;
    print('[NEW_WS] Scheduling reconnection attempt $_reconnectAttempts/$_maxReconnectAttempts in ${_reconnectDelay.inSeconds} seconds');
    
    _reconnectTimer = Timer(_reconnectDelay, () {
      if (_state == WebSocketState.reconnecting && !_manuallyDisconnected) {
        print('[NEW_WS] Executing reconnection attempt $_reconnectAttempts/$_maxReconnectAttempts');
        _attemptConnection();
      } else {
        print('[NEW_WS] Reconnection attempt cancelled - state: $_state, manual disconnect: $_manuallyDisconnected');
      }
    });
  }

  /// Update WebSocket state
  void _setState(WebSocketState newState) {
    if (_state != newState) {
      final oldState = _state;
      _state = newState;
      _stateController.add(_state);
      print('[NEW_WS] State changed: $oldState -> $_state');

      if (_isBackground) {
        FlutterBackgroundService().invoke('onStateChanged', {'state': newState.index});
      }
    }
  }

  /// Update driver status
  void _setDriverStatus(DriverStatus newStatus) {
    if (_driverStatus != newStatus) {
      final oldStatus = _driverStatus;
      _driverStatus = newStatus;
      _driverStatusController.add(_driverStatus);
      print('[NEW_WS] Driver status changed: $oldStatus -> $_driverStatus');

      if (_isBackground) {
        FlutterBackgroundService().invoke('onDriverStatusChanged', {'status': newStatus.index});
      }
    }
  }

  /// Clean up resources
  void _cleanup() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    
    _stopLocationUpdates();
    
    _assignmentTimeoutTimer?.cancel();
    _assignmentTimeoutTimer = null;
    
    // Complete any pending requests with error
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Connection closed'));
      }
    }
    _pendingRequests.clear();
    
    _reconnectAttempts = 0;
    
    if (_channel != null) {
      try {
        _channel!.sink.close();
      } catch (e) {
        print('[NEW_WS] Error closing WebSocket: $e');
      }
      _channel = null;
    }
  }

  /// Handle app background/foreground
  void onAppBackground() {
    print('[NEW_WS] App backgrounded - maintaining connection for location updates');
    // WebSocket should remain connected for location updates during deliveries
    // Don't do anything special - just let connection continue
  }

  void onAppForeground() {
    print('[NEW_WS] App foregrounded - checking connection status');
    
    // Reset reconnection attempts when coming back to foreground
    _reconnectAttempts = 0;
    
    // Check if we need to reconnect
    if (_state == WebSocketState.disconnected || _state == WebSocketState.failed) {
      print('[NEW_WS] Attempting to reconnect after foreground');
      if (!_manuallyDisconnected) {
        connect();
      }
    } else if (_state == WebSocketState.reconnecting) {
      print('[NEW_WS] Already reconnecting - continuing attempts');
      // Continue reconnecting but reset attempt counter
      _reconnectAttempts = 0;
    } else if (_state == WebSocketState.connected) {
      print('[NEW_WS] Connection is healthy');
      // Send a ping to verify connection is still working
      _sendPing();
    }
  }

  /// Send ping message to verify connection
  void _sendPing() {
    try {
      final requestId = _generateRequestId();
      final pingMessage = {
        'messageType': 'PING',
        'payload': {
          'timestamp': DateTime.now().toIso8601String(),
        },
        'requestId': requestId,
      };
      _sendMessage(pingMessage);
    } catch (e) {
      print('[NEW_WS] Ping failed - connection may be broken: $e');
      // If ping fails, trigger reconnection
      _onConnectionFailed('Ping failed');
    }
  }

  /// Dispose of the service
  void dispose() {
    _cleanup();
    _stateController.close();
    _errorController.close();
    _driverStatusController.close();
    _assignmentController.close();
    _orderAssignmentController.close();
    _notificationController.close();
  }
}
