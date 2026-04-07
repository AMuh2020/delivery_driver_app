import 'package:delivery_driver_app/services/ws/ws_types.dart';
import 'package:flutter/material.dart';

class StatusCard extends StatefulWidget {
  final WebSocketState currentWebSocketState;
  final bool isLocationTracking;
  const StatusCard({
    super.key,
    required this.currentWebSocketState,
    required this.isLocationTracking,
  });

  @override
  State<StatusCard> createState() => _StatusCardState();
}

class _StatusCardState extends State<StatusCard> {
  Widget _buildStatusCard(String title, String status, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            status,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _getConnectionStatusText() {
    switch (widget.currentWebSocketState) {
      case WebSocketState.connected:
        return 'Connected';
      case WebSocketState.connecting:
        return 'Connecting...';
      case WebSocketState.reconnecting:
        return 'Reconnecting...';
      case WebSocketState.failed:
        return 'Failed';
      case WebSocketState.disconnected:
        return 'Disconnected';
    }
  }

  Color _getConnectionStatusColor() {
    switch (widget.currentWebSocketState) {
      case WebSocketState.connected:
        return Colors.green;
      case WebSocketState.connecting:
      case WebSocketState.reconnecting:
        return Colors.orange;
      case WebSocketState.failed:
        return Colors.red;
      case WebSocketState.disconnected:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildStatusCard(
            'Connection',
            _getConnectionStatusText(),
            _getConnectionStatusColor(),
            Icons.signal_cellular_alt,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusCard(
            'Location',
            widget.isLocationTracking ? 'Sharing' : 'Ready',
            widget.isLocationTracking ? Colors.green : Colors.blue,
            Icons.location_on,
          ),
        ),
      ],
    );
  }
}

