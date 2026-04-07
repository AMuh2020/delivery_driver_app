import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:delivery_driver_app/services/location_service.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/services/ws/ws_bridge.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';

/// Manages the actual WebSocket connection and logic within the background isolate.
class WsManager {
  final ServiceInstance _service;
  final SharedPreferencesService _prefs = SharedPreferencesService();
  final LocationService _locationService = LocationService();

  // Connection State
  WebSocketChannel? _channel;
  WebSocketState _state = WebSocketState.disconnected;
  DriverStatus _driverStatus = DriverStatus.offline;
  CurrentAssignment? _currentAssignment;
  String? _userId;

  // Configuration
  final String _wsUrl = 'ws://${globals.host}/ws/driver/';
  final Duration _reconnectDelay = const Duration(seconds: 5);
  final Duration _availableLocationInterval = const Duration(seconds: 60);
  final Duration _assignedLocationInterval = const Duration(seconds: 10);
  final Duration _deliveryLocationInterval = const Duration(seconds: 5);
  final int _maxReconnectAttempts = 5;

  // Tracking
  int _reconnectAttempts = 0;
  bool _manuallyDisconnected = false;
  Timer? _reconnectTimer;
  Timer? _locationTimer;
  int _messageIdCounter = 0;
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  // Internal Streams for local isolate listeners (e.g. Notifications)
  final _stateController = StreamController<WebSocketState>.broadcast();
  final _statusController = StreamController<DriverStatus>.broadcast();
  final _assignmentController = StreamController<CurrentAssignment?>.broadcast();

  Stream<WebSocketState> get stateStream => _stateController.stream;
  Stream<DriverStatus> get driverStatusStream => _statusController.stream;
  Stream<CurrentAssignment?> get assignmentStream => _assignmentController.stream;

  // Getters for notification update logic
  WebSocketState get currentState => _state;
  DriverStatus get driverStatus => _driverStatus;
  CurrentAssignment? get currentAssignment => _currentAssignment;

  WsManager(this._service) {
    _setupBridge();
  }

  /// Initialize and notify UI that we are ready
  Future<void> init() async {
    await _prefs.init();
    _userId = _prefs.getString('user_id');
    
    // Load persisted state if any
    final assignmentJson = _prefs.getJson('current_assignment');
    if (assignmentJson != null) {
      _currentAssignment = CurrentAssignment.fromJson(assignmentJson);
      _driverStatus = DriverStatus.onAssignment;
    }

    _service.invoke(WsBridge.evtReady);
    print('[WsManager] Initialized and ready');
  }

  void _setupBridge() {
    _service.on(WsBridge.cmdConnect).listen((_) => connect());
    _service.on(WsBridge.cmdDisconnect).listen((_) => disconnect());
    _service.on(WsBridge.cmdQueryStatus).listen((_) => _broadcastStatus());
    
    // Order Actions
    _service.on(WsBridge.cmdAcceptOrder).listen((e) => _handleClientCommand(WsBridge.cmdAcceptOrder, e));
    _service.on(WsBridge.cmdRejectOrder).listen((e) => _handleClientCommand(WsBridge.cmdRejectOrder, e));
    _service.on(WsBridge.cmdConfirmPickup).listen((e) => _handleClientCommand(WsBridge.cmdConfirmPickup, e));
    _service.on(WsBridge.cmdCompleteDelivery).listen((e) => _handleClientCommand(WsBridge.cmdCompleteDelivery, e));
  }

  void _handleClientCommand(String command, Map<String, dynamic>? params) async {
    try {
      switch (command) {
        case WsBridge.cmdAcceptOrder:
          await acceptOrder(params?['orderId']);
          break;
        case WsBridge.cmdRejectOrder:
          await rejectOrder(params?['orderId'], reason: params?['reason']);
          break;
        case WsBridge.cmdConfirmPickup:
          await confirmOrderPickup(params?['orderId']);
          break;
        case WsBridge.cmdCompleteDelivery:
          await completeDelivery(params?['orderId'], params?['confirmationCode']);
          break;
      }
      _service.invoke(WsBridge.evtCommandAck, WsBridge.formatAck(command, true));
    } catch (e) {
      _service.invoke(WsBridge.evtCommandAck, WsBridge.formatAck(command, false, error: e.toString()));
    }
  }

  void _broadcastStatus() {
    _service.invoke(WsBridge.evtStateChanged, {'state': _state.index});
    _service.invoke(WsBridge.evtDriverStatusChanged, {'status': _driverStatus.index});
    _service.invoke(WsBridge.evtAssignmentChanged, _currentAssignment?.toJson());
  }

  // --- WebSocket Core ---

  Future<void> connect() async {
    if (_state == WebSocketState.connecting || _state == WebSocketState.connected) return;

    final authToken = _prefs.getString('auth_token');
    _userId = _prefs.getString('user_id');

    if (authToken == null || _userId == null) {
      _onError('Missing credentials for WebSocket');
      return;
    }

    _manuallyDisconnected = false;
    _reconnectAttempts = 0;
    _setState(WebSocketState.connecting);

    try {
      _channel = IOWebSocketChannel.connect(
        Uri.parse(_wsUrl),
        headers: {'Authorization': 'Token $authToken'},
      );

      _channel!.stream.listen(
        _onMessage,
        onError: (e) => _onError(e.toString()),
        onDone: _onConnectionClosed,
      );

      _setState(WebSocketState.connected);
      print('[WsManager] Connected to server');
    } catch (e) {
      _onConnectionFailed('Connection failed: $e');
    }
  }

  void disconnect() {
    _manuallyDisconnected = true;
    _setDriverStatus(DriverStatus.offline);
    _setState(WebSocketState.disconnected);
    _cleanup();
  }

  void _onMessage(dynamic message) {
    try {
      final Map<String, dynamic> data = jsonDecode(message as String);
      final type = data['messageType'];
      final payload = data['payload'] ?? {};
      print("[WsManager] Received message: $type");
      switch (type) {
        case 'DRIVER_STATUS_RESTORE':
          _handleStatusRestore(payload);
          break;
        case 'STATUS_UPDATE':
        case 'DRIVER_STATUS_UPDATE':
          _handleStatusUpdate(payload);
          break;
        case 'ORDER_ASSIGNMENT_REQUEST':
          _service.invoke(WsBridge.evtOrderRequest, payload);
          break;
        case 'ORDER_ACCEPTED_DETAILS':
          _handleOrderAccepted(payload);
          break;
        case 'ORDER_READY_FOR_PICKUP':
          _handleReadyForPickup(payload);
          break;
        case 'ACK_SUCCESS':
          _handleAck(data, isError: false);
          break;
        case 'ACK_ERROR':
          _handleAck(data, isError: true);
          break;
        case 'PONG':
          _reconnectAttempts = 0;
          break;
      }
    } catch (e) {
      print('[WsManager] Message parse error: $e');
    }
  }

  // --- Actions ---

  Future<void> acceptOrder(String orderId) async {
    await _sendRequest('DRIVER_ACCEPT_ORDER', {'orderId': orderId, 'driverId': _userId});
  }

  Future<void> rejectOrder(String orderId, {String? reason}) async {
    await _sendRequest('DRIVER_REJECT_ORDER', {
      'orderId': orderId,
      'driverId': _userId,
      if (reason != null) 'reason': reason,
    });
  }

  Future<void> confirmOrderPickup(String orderId) async {
    await _sendRequest('DRIVER_ORDER_PICKUP', {'orderId': orderId, 'driverId': _userId});
    if (_currentAssignment?.orderId == orderId) {
      _updateAssignment(_currentAssignment!.copyWith(phase: AssignmentPhase.enRouteDelivery));
      _startLocationUpdates();
    }
  }

  Future<void> completeDelivery(String orderId, String code) async {
    await _sendRequest('DRIVER_DELIVERY_COMPLETE', {
      'orderId': orderId,
      'driverId': _userId,
      'confirmationCode': code,
    });
    _setDriverStatus(DriverStatus.available);
    _updateAssignment(null);
    _startLocationUpdates();
  }

  // --- Helpers ---

  Future<Map<String, dynamic>> _sendRequest(String type, Map<String, dynamic> payload) async {
    if (_state != WebSocketState.connected) throw Exception('Not connected');
    
    final requestId = '${_userId}_${++_messageIdCounter}_${DateTime.now().millisecondsSinceEpoch}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[requestId] = completer;

    final message = {'messageType': type, 'payload': payload, 'requestId': requestId};
    _channel!.sink.add(jsonEncode(message));

    return completer.future.timeout(const Duration(seconds: 15), onTimeout: () {
      _pendingRequests.remove(requestId);
      throw TimeoutException('Request $type timed out');
    });
  }

  void _handleAck(Map<String, dynamic> data, {required bool isError}) {
    final requestId = data['payload']?['originalRequestId'];
    if (requestId != null && _pendingRequests.containsKey(requestId)) {
      if (isError) {
        _pendingRequests[requestId]!.completeError(data['payload']?['error'] ?? 'Unknown error');
      } else {
        _pendingRequests[requestId]!.complete(data);
      }
      _pendingRequests.remove(requestId);
    }
  }

  void _handleStatusRestore(Map<String, dynamic> data) {
    print("[WsManager] Handling status restore");
    // print("[WsManager] Data: $data");
    if (data['status'] == 'ON_ORDER_ASSIGNMENT') {
      final payload = data['payload'];
      if (payload == null) return;
      print("[WsManager] Restoring assignment for order: ${payload['orderId']}");
      _updateAssignment(CurrentAssignment.fromJson(payload));
      _setDriverStatus(DriverStatus.onAssignment);
    } else {
      _updateAssignment(null);
      _setDriverStatus(DriverStatus.available);
    }
    _startLocationUpdates();
  }

  void _handleStatusUpdate(Map<String, dynamic> payload) {
    final status = payload['status']?.toString().toUpperCase();
    if (status == 'AVAILABLE') {
      _setDriverStatus(DriverStatus.available);
      _updateAssignment(null);
    } else if (status == 'OFFLINE') {
      _setDriverStatus(DriverStatus.offline);
    }
    _startLocationUpdates();
  }

  void _handleOrderAccepted(Map<String, dynamic> payload) {
    _updateAssignment(CurrentAssignment.fromJson(payload));
    _setDriverStatus(DriverStatus.onAssignment);
    _startLocationUpdates();
  }

  void _handleReadyForPickup(Map<String, dynamic> payload) {
    if (_currentAssignment?.orderId == payload['orderId']) {
      _updateAssignment(_currentAssignment!.copyWith(phase: AssignmentPhase.readyForPickup));
    }
  }

  void _updateAssignment(CurrentAssignment? assignment) {
    _currentAssignment = assignment;
    _assignmentController.add(assignment);
    if (assignment != null) {
      _prefs.setJson('current_assignment', assignment.toJson());
    } else {
      _prefs.remove('current_assignment');
    }
    _service.invoke(WsBridge.evtAssignmentChanged, assignment?.toJson());
  }

  void _startLocationUpdates() {
    _locationTimer?.cancel();
    if (_driverStatus == DriverStatus.offline) return;

    var interval = _availableLocationInterval;
    if (_driverStatus == DriverStatus.onAssignment) {
      interval = _currentAssignment?.phase == AssignmentPhase.enRouteDelivery 
          ? _deliveryLocationInterval 
          : _assignedLocationInterval;
    }

    _locationTimer = Timer.periodic(interval, (_) => _sendLocation());
    _sendLocation();
  }

  Future<void> _sendLocation() async {
    if (_state != WebSocketState.connected) return;
    try {
      final pos = await _locationService.getCurrentLocation();
      _channel!.sink.add(jsonEncode({
        'messageType': 'DRIVER_LOCATION_UPDATE',
        'payload': {'latitude': pos.latitude, 'longitude': pos.longitude},
        'requestId': 'loc_${DateTime.now().millisecondsSinceEpoch}'
      }));
    } catch (e) {
      print('[WsManager] Location failed: $e');
    }
  }

  void _setState(WebSocketState state) {
    _state = state;
    _stateController.add(state);
    _service.invoke(WsBridge.evtStateChanged, {'state': state.index});
  }

  void _setDriverStatus(DriverStatus status) {
    _driverStatus = status;
    _statusController.add(status);
    _service.invoke(WsBridge.evtDriverStatusChanged, {'status': status.index});
  }

  void _onConnectionClosed() {
    if (!_manuallyDisconnected) {
      _setState(WebSocketState.reconnecting);
      _scheduleReconnect();
    }
  }

  void _onConnectionFailed(String err) {
    _onError(err);
    if (!_manuallyDisconnected) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    if (_reconnectAttempts++ < _maxReconnectAttempts) {
      _reconnectTimer = Timer(_reconnectDelay, connect);
    } else {
      _setState(WebSocketState.failed);
    }
  }

  void _onError(String err) {
    _service.invoke(WsBridge.evtError, {'error': err});
  }

  void _cleanup() {
    _reconnectTimer?.cancel();
    _locationTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _pendingRequests.clear();
  }
}
