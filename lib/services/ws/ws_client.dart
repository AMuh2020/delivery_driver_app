import 'dart:async';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:delivery_driver_app/services/ws/ws_bridge.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';

/// WebSocket client that runs in the Foreground (UI) isolate.
/// It proxies all commands to the [WsManager] running in the background isolate.
class WsClient {
  static final WsClient _instance = WsClient._internal();
  factory WsClient() => _instance;

  final FlutterBackgroundService _service = FlutterBackgroundService();
  
  // Local State Cache
  WebSocketState _state = WebSocketState.disconnected;
  DriverStatus _driverStatus = DriverStatus.offline;
  CurrentAssignment? _currentAssignment;
  
  // Handshake
  final Completer<void> _readyCompleter = Completer<void>();
  Future<void> get ready => _readyCompleter.future;

  // Stream Controllers
  final _stateController = StreamController<WebSocketState>.broadcast();
  final _statusController = StreamController<DriverStatus>.broadcast();
  final _assignmentController = StreamController<CurrentAssignment?>.broadcast();
  final _orderRequestController = StreamController<OrderAssignmentRequest>.broadcast();
  final _notificationController = StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  // Command Acknowledgment Map
  final Map<String, Completer<bool>> _ackCompleters = {};

  WsClient._internal() {
    _setupListeners();
  }

  void _setupListeners() {
    _service.on(WsBridge.evtReady).listen((_) {
      if (!_readyCompleter.isCompleted) {
        print('[WsClient] Background handshake received: READY');
        _readyCompleter.complete();
      }
    });

    _service.on(WsBridge.evtStateChanged).listen((event) {
      if (event == null) return;
      _state = WebSocketState.values[event['state'] as int];
      _stateController.add(_state);
    });

    _service.on(WsBridge.evtDriverStatusChanged).listen((event) {
      if (event == null) return;
      _driverStatus = DriverStatus.values[event['status'] as int];
      _statusController.add(_driverStatus);
    });

    _service.on(WsBridge.evtAssignmentChanged).listen((event) {
      _currentAssignment = event == null ? null : CurrentAssignment.fromJson(event);
      _assignmentController.add(_currentAssignment);
    });

    _service.on(WsBridge.evtOrderRequest).listen((event) {
      if (event == null) return;
      _orderRequestController.add(OrderAssignmentRequest.fromJson(event));
    });

    _service.on(WsBridge.evtNotification).listen((event) {
      if (event == null) return;
      _notificationController.add(event);
    });

    _service.on(WsBridge.evtError).listen((event) {
      if (event == null) return;
      _errorController.add(event['error'].toString());
    });

    _service.on(WsBridge.evtCommandAck).listen((event) {
      if (event == null) return;
      final command = event['command'];
      final success = event['success'] as bool;
      if (command != null && _ackCompleters.containsKey(command)) {
        _ackCompleters[command]!.complete(success);
        _ackCompleters.remove(command);
      }
    });
  }

  // --- Getters ---
  WebSocketState get currentState => _state;
  DriverStatus get driverStatus => _driverStatus;
  CurrentAssignment? get currentAssignment => _currentAssignment;
  bool get isConnected => _state == WebSocketState.connected;

  // --- Streams ---
  Stream<WebSocketState> get stateStream => _stateController.stream;
  Stream<DriverStatus> get statusStream => _statusController.stream;
  Stream<CurrentAssignment?> get assignmentStream => _assignmentController.stream;
  Stream<OrderAssignmentRequest> get orderRequestStream => _orderRequestController.stream;
  Stream<Map<String, dynamic>> get notificationStream => _notificationController.stream;
  Stream<String> get errorStream => _errorController.stream;

  // --- Actions ---

  Future<void> connect() async {
    final isRunning = await _service.isRunning();
    if (!isRunning) {
      await _service.startService();
    }
    // Wait for manager to be ready before sending connect
    await ready.timeout(const Duration(seconds: 5), onTimeout: () => print('[WsClient] Handshake timeout, still trying...'));
    _service.invoke(WsBridge.cmdConnect);
  }

  void disconnect() => _service.invoke(WsBridge.cmdDisconnect);
  void queryStatus() => _service.invoke(WsBridge.cmdQueryStatus);

  Future<bool> acceptOrder(String orderId) => _invokeWithAck(WsBridge.cmdAcceptOrder, {'orderId': orderId});
  Future<bool> rejectOrder(String orderId, {String? reason}) => _invokeWithAck(WsBridge.cmdRejectOrder, {'orderId': orderId, 'reason': reason});
  Future<bool> confirmPickup(String orderId) => _invokeWithAck(WsBridge.cmdConfirmPickup, {'orderId': orderId});
  Future<bool> completeDelivery(String orderId, String code) => _invokeWithAck(WsBridge.cmdCompleteDelivery, {'orderId': orderId, 'confirmationCode': code});

  Future<bool> _invokeWithAck(String method, Map<String, dynamic> params) {
    final completer = Completer<bool>();
    _ackCompleters[method] = completer;
    _service.invoke(method, params);
    return completer.future.timeout(const Duration(seconds: 20), onTimeout: () {
      _ackCompleters.remove(method);
      return false;
    });
  }

  void dispose() {
    _stateController.close();
    _statusController.close();
    _assignmentController.close();
    _orderRequestController.close();
    _notificationController.close();
    _errorController.close();
  }
}
