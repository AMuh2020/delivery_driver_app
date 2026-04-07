import 'dart:async';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/ws/ws_client.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';

class HomeController extends ChangeNotifier {
  final WsClient _wsClient = WsClient();
  
  // UI State
  WebSocketState _webSocketState = WebSocketState.disconnected;
  DriverStatus _driverStatus = DriverStatus.offline;
  CurrentAssignment? _currentAssignment;
  OrderAssignmentRequest? _currentOrderRequest;
  bool _isProcessingAction = false;
  
  // Subscriptions
  StreamSubscription? _stateSub;
  StreamSubscription? _statusSub;
  StreamSubscription? _assignmentSub;
  StreamSubscription? _requestSub;
  StreamSubscription? _errorSub;

  // Getters
  WebSocketState get webSocketState => _webSocketState;
  DriverStatus get driverStatus => _driverStatus;
  CurrentAssignment? get currentAssignment => _currentAssignment;
  OrderAssignmentRequest? get currentOrderRequest => _currentOrderRequest;
  bool get isProcessing => _isProcessingAction;
  
  bool get isOnline => _webSocketState == WebSocketState.connected || 
                       _webSocketState == WebSocketState.reconnecting ||
                       _webSocketState == WebSocketState.connecting;
  bool get isAvailable => _driverStatus == DriverStatus.available;
  bool get isOnAssignment => _driverStatus == DriverStatus.onAssignment;

  HomeController() {
    _initialize();
  }

  void _initialize() {
    _webSocketState = _wsClient.currentState;
    _driverStatus = _wsClient.driverStatus;
    _currentAssignment = _wsClient.currentAssignment;

    _stateSub = _wsClient.stateStream.listen((state) {
      _webSocketState = state;
      notifyListeners();
    });

    _statusSub = _wsClient.statusStream.listen((status) {
      _driverStatus = status;
      notifyListeners();
    });

    _assignmentSub = _wsClient.assignmentStream.listen((assignment) {
      _currentAssignment = assignment;
      notifyListeners();
    });

    _requestSub = _wsClient.orderRequestStream.listen((request) {
      _currentOrderRequest = request;
      notifyListeners();
    });

    _errorSub = _wsClient.errorStream.listen((error) {
      print('[HomeController] Error: $error');
    });

    // Initial status query to sync with background
    _wsClient.queryStatus();

    // Check for active assignment to auto-connect
    _autoConnectIfAssignmentExists();
  }

  void _autoConnectIfAssignmentExists() {
    final assignment = SharedPreferencesService().getJson('current_assignment');
    if (assignment != null && !isOnline) {
      print('[HomeController] Active assignment found, auto-connecting...');
      _wsClient.connect();
    }
  }

  /// Toggles availability. This starts/stops the WebSocket connection.
  Future<void> toggleAvailability() async {
    if (_isProcessingAction) return;
    _isProcessingAction = true;
    notifyListeners();

    try {
      if (isOnline) {
        if (isOnAssignment) {
          throw Exception('Cannot go offline during an active assignment');
        }
        _wsClient.disconnect();
      } else {
        await _wsClient.connect();
      }
    } finally {
      _isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<void> acceptOrder() async {
    if (_currentOrderRequest == null || _isProcessingAction) return;
    _isProcessingAction = true;
    notifyListeners();
    
    try {
      final success = await _wsClient.acceptOrder(_currentOrderRequest!.orderId);
      if (success) {
        _currentOrderRequest = null;
      }
    } finally {
      _isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<void> rejectOrder({String? reason}) async {
    if (_currentOrderRequest == null || _isProcessingAction) return;
    _isProcessingAction = true;
    notifyListeners();
    
    try {
      final success = await _wsClient.rejectOrder(_currentOrderRequest!.orderId, reason: reason);
      if (success) {
        _currentOrderRequest = null;
      }
    } finally {
      _isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<void> confirmPickup() async {
    if (_currentAssignment == null) return;
    await _wsClient.confirmPickup(_currentAssignment!.orderId);
  }

  Future<void> completeDelivery(String code) async {
    if (_currentAssignment == null) return;
    await _wsClient.completeDelivery(_currentAssignment!.orderId, code);
  }
  
  void clearRequest() {
    _currentOrderRequest = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _statusSub?.cancel();
    _assignmentSub?.cancel();
    _requestSub?.cancel();
    _errorSub?.cancel();
    super.dispose();
  }
}
