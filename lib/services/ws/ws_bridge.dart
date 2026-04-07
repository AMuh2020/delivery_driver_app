/// Constants and utilities for communication between Foreground (UI) and Background isolates.
class WsBridge {
  // Command Events (UI -> Background)
  static const String cmdConnect = 'connect';
  static const String cmdDisconnect = 'disconnect';
  static const String cmdQueryStatus = 'queryStatus';
  static const String cmdAcceptOrder = 'acceptOrder';
  static const String cmdRejectOrder = 'rejectOrder';
  static const String cmdConfirmPickup = 'confirmOrderPickup';
  static const String cmdCompleteDelivery = 'completeDelivery';

  // Status/Data Events (Background -> UI)
  static const String evtReady = 'onReady'; // Handshake: Background is fully initialized
  static const String evtStateChanged = 'onStateChanged';
  static const String evtDriverStatusChanged = 'onDriverStatusChanged';
  static const String evtAssignmentChanged = 'onAssignmentChanged';
  static const String evtOrderRequest = 'onOrderAssignmentRequest';
  static const String evtNotification = 'onNotification';
  static const String evtError = 'onError';
  
  // Acknowledgment Events (Background -> UI)
  static const String evtCommandAck = 'onCommandAck';

  // Helper to format consistent messages for the bridge
  static Map<String, dynamic> formatAck(String command, bool success, {String? error, Map<String, dynamic>? data}) {
    return {
      'command': command,
      'success': success,
      'error': error,
      'data': data,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }
}
