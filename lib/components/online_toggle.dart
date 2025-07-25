import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/ws_service.dart';

class OnlineToggle extends StatelessWidget {
  final bool isOnline;
  final bool isWebSocketConnected;
  final WsService wsService;
  final VoidCallback onToggle;
  
  const OnlineToggle({
    super.key,
    required this.isOnline,
    required this.isWebSocketConnected,
    required this.wsService,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            isOnline ? Icons.work : Icons.work_off,
            color: isOnline ? Colors.green : Colors.grey,
            size: 32,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wsService.isOnAssignment ? 'Delivery Mode - Location Tracking Active' : 
                  (isOnline ? (wsService.currentState == WebSocketState.reconnecting ? 'Reconnecting...' : 'You are online') : 'You are offline'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  wsService.isOnAssignment ? 'Cannot disconnect during delivery' :
                  (isOnline ? (wsService.currentState == WebSocketState.reconnecting ? 'Attempting to reconnect to server' : 'Ready to receive orders') : 
                    isWebSocketConnected ? 'Tap to go online' : 'Tap to try connecting'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: isOnline,
            onChanged: wsService.isOnAssignment ? null : (value) => onToggle(),
            activeColor: Colors.green,
          ),
        ],
      ),
    );
  }
}
