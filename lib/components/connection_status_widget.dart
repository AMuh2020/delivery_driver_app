import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';

class ConnectionStatusWidget extends StatelessWidget {
  final WebSocketState connectionState;
  final bool isOnline;
  final int reconnectAttempts;

  const ConnectionStatusWidget({
    super.key,
    required this.connectionState,
    required this.isOnline,
    required this.reconnectAttempts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _getStatusColor().withOpacity(0.1),
        border: Border.all(color: _getStatusColor().withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getStatusIcon(),
            color: _getStatusColor(),
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            _getStatusText(),
            style: TextStyle(
              color: _getStatusColor(),
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor() {
    if (!isOnline) return Colors.grey;
    
    switch (connectionState) {
      case WebSocketState.connected:
        return Colors.green;
      case WebSocketState.connecting:
        return Colors.orange;
      case WebSocketState.reconnecting:
        return Colors.amber;
      case WebSocketState.disconnected:
        return Colors.grey;
      case WebSocketState.failed:
        return Colors.red;
    }
  }

  IconData _getStatusIcon() {
    if (!isOnline) return Icons.power_settings_new;
    
    switch (connectionState) {
      case WebSocketState.connected:
        return Icons.wifi;
      case WebSocketState.connecting:
      case WebSocketState.reconnecting:
        return Icons.wifi_off;
      case WebSocketState.disconnected:
        return Icons.wifi_off;
      case WebSocketState.failed:
        return Icons.error;
    }
  }

  String _getStatusText() {
    if (!isOnline) return 'Offline';
    
    switch (connectionState) {
      case WebSocketState.connected:
        return 'Connected';
      case WebSocketState.connecting:
        return 'Connecting...';
      case WebSocketState.reconnecting:
        return reconnectAttempts > 0 
            ? 'Reconnecting ($reconnectAttempts)...' 
            : 'Reconnecting...';
      case WebSocketState.disconnected:
        return 'Disconnected';
      case WebSocketState.failed:
        return 'Connection Failed';
    }
  }
}
