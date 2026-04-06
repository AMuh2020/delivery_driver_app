import 'dart:async';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';

class HomeController extends ChangeNotifier {
  final WsService _wsService = WsService();
  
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
  
  bool get isOnline => _webSocketState == WebSocketState.connected || _webSocketState == WebSocketState.reconnecting;
  bool get isAvailable => _driverStatus == DriverStatus.available;
  bool get isOnAssignment => _driverStatus == DriverStatus.onAssignment;

  HomeController() {
    _initialize();
  }

  void _initialize() {
    _webSocketState = _wsService.currentState;
    _driverStatus = _wsService.driverStatus;
    _currentAssignment = _wsService.currentAssignment;

    _stateSub = _wsService.stateStream.listen((state) {
      _webSocketState = state;
      notifyListeners();
    });

    _statusSub = _wsService.driverStatusStream.listen((status) {
      _driverStatus = status;
      notifyListeners();
    });

    _assignmentSub = _wsService.assignmentStream.listen((assignment) {
      _currentAssignment = assignment;
      notifyListeners();
    });

    _requestSub = _wsService.orderAssignmentStream.listen((request) {
      _currentOrderRequest = request;
      notifyListeners();
    });

    _errorSub = _wsService.errorStream.listen((error) {
      print('[HomeController] Error: $error');
    });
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
        _wsService.disconnect();
      } else {
        await _wsService.connect();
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
      await _wsService.acceptOrder(_currentOrderRequest!.orderId);
      _currentOrderRequest = null;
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
      await _wsService.rejectOrder(_currentOrderRequest!.orderId, reason: reason);
      _currentOrderRequest = null;
    } finally {
      _isProcessingAction = false;
      notifyListeners();
    }
  }

  Future<void> confirmPickup() async {
    if (_currentAssignment == null) return;
    await _wsService.confirmOrderPickup(_currentAssignment!.orderId);
  }

  Future<void> completeDelivery(String code) async {
    if (_currentAssignment == null) return;
    await _wsService.completeDelivery(_currentAssignment!.orderId, code);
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
