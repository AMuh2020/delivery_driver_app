/// WebSocket connection states
enum WebSocketState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  failed,
}

/// Driver availability status
enum DriverStatus {
  offline,
  available,
  onAssignment,
}
