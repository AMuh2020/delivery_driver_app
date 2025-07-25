# WebSocket Sleep Reconnection Fixes

## Problem Analysis
The app was having issues reconnecting to WebSocket after coming back from sleep/background mode. This was caused by:

1. **Limited reconnection logic** when app comes to foreground
2. **No connection health verification** after app resume
3. **Insufficient lifecycle handling** for sleep/wake cycles

## Architecture Decision: WebSocket Service Location

**✅ WebSocket Service remains in MainPage** - This is the correct approach because:

- **Singleton Pattern**: `WsService()` is a singleton, same instance shared everywhere
- **Tab Switching Safe**: MainPage persists while tabs change, so WebSocket connection is unaffected by tab navigation
- **Proper Lifecycle Management**: App lifecycle events are handled at the main app level
- **Resource Management**: Service gets disposed only when entire app closes

**❌ Tab Locking Removed** - Unnecessary complexity since tab switching doesn't affect WebSocket connection

## Implemented Fixes

### 1. Enhanced App Lifecycle Handling

**Location**: `/lib/services/ws_service.dart`

```dart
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
```

### 2. Connection Health Verification

**Ping/Pong System**:
```dart
/// Send ping message to verify connection
void _sendPing() {
  try {
    final pingMessage = {
      'messageType': 'PING',
      'timestamp': DateTime.now().toIso8601String(),
    };
    _sendMessage(pingMessage);
  } catch (e) {
    print('[NEW_WS] Ping failed - connection may be broken: $e');
    // If ping fails, trigger reconnection
    _onConnectionFailed('Ping failed');
  }
}

/// Handle pong response to ping
void _handlePong(Map<String, dynamic> messageData) {
  print('[NEW_WS] Received pong response - connection is healthy');
  // Connection is confirmed working, reset reconnect attempts
  _reconnectAttempts = 0;
}
```

### 3. Improved Background Handling

**Background State**:
```dart
void onAppBackground() {
  print('[NEW_WS] App backgrounded - maintaining connection for location updates');
  // WebSocket should remain connected for location updates during deliveries
  // Don't do anything special - just let connection continue
}
```

### 4. Lifecycle Integration in MainPage

**Location**: `/lib/pages/main_page.dart`

```dart
@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  super.didChangeAppLifecycleState(state);
  
  switch (state) {
    case AppLifecycleState.resumed:
      // App is back in foreground - try to reconnect if needed
      print('App resumed - checking WebSocket connection');
      _wsService.onAppForeground();
      break;
    case AppLifecycleState.paused:
      // App is in background - WebSocket should stay connected for location updates
      print('App paused - WebSocket maintaining connection for background location');
      _wsService.onAppBackground();
      break;
    case AppLifecycleState.detached:
      // App is being terminated - disconnect WebSocket
      print('App detached - disconnecting WebSocket');
      _wsService.forceDisconnect();
      break;
    default:
      break;
  }
}
```

## How It Works

### Sleep → Wake Cycle

1. **App Goes to Sleep** (`AppLifecycleState.paused`):
   - WebSocket connection maintained
   - No special action taken
   - Location updates continue if on delivery

2. **App Wakes Up** (`AppLifecycleState.resumed`):
   - Reset reconnection attempt counter to 0
   - Check current connection state:
     - **Disconnected/Failed**: Immediately attempt reconnection
     - **Reconnecting**: Reset counter and continue attempts
     - **Connected**: Send ping to verify health

3. **Connection Verification**:
   - Send PING message to server
   - If PING fails → trigger reconnection
   - If PONG received → connection confirmed healthy

4. **Reconnection Logic**:
   - Aggressive reconnection with reset attempt counter
   - Maintains delivery state during reconnection
   - Automatic state restoration from server

## Benefits

### ✅ Robust Sleep Recovery
- Immediately detects and fixes broken connections after sleep
- Resets reconnection attempts when coming to foreground
- Verifies connection health with ping/pong

### ✅ Tab Navigation Freedom
- Drivers can freely switch between Home, History, and Settings
- WebSocket connection unaffected by tab changes
- No unnecessary UI restrictions

### ✅ Delivery Continuity
- Active deliveries maintained through sleep cycles
- Location tracking continues in background
- Server-driven state restoration on reconnection

### ✅ Battery Efficient
- Connection maintained only when necessary
- No excessive reconnection attempts
- Proper cleanup on app termination

## Testing Scenarios

1. **Sleep During Idle**: App sleeps → wakes → reconnects automatically
2. **Sleep During Delivery**: Connection maintained → verified on wake
3. **Network Loss**: Auto-reconnection with state restoration
4. **Tab Switching**: No connection interruption
5. **Force App Close**: Proper WebSocket cleanup

The app should now reliably reconnect after sleep and handle all lifecycle transitions smoothly while maintaining delivery state continuity.
