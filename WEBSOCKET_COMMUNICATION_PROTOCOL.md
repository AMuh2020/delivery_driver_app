# WebSocket Communication Protocol - Delivery Driver App

## Overview
This document explains the complete WebSocket communication protocol between the delivery driver app and the server. The protocol implements a 4-phase delivery flow with server-driven state management.

## Table of Contents
1. [Architecture Overview](#architecture-overview)
2. [Connection Flow](#connection-flow)
3. [Message Types](#message-types)
4. [4-Phase Delivery Flow](#4-phase-delivery-flow)
5. [Driver Status Management](#driver-status-management)
6. [Assignment Management](#assignment-management)
7. [Error Handling](#error-handling)
8. [Implementation Details](#implementation-details)

## Architecture Overview

### Key Principles
- **Server-Driven State**: The server maintains the authoritative state for all driver assignments
- **Automatic Recovery**: Connection drops are handled with automatic reconnection and state restoration
- **Phase-Based Flow**: Delivery process follows 4 distinct phases with clear transitions
- **Real-Time Updates**: All status changes are communicated immediately via WebSocket

### Components
- **Driver App**: Flutter application with WebSocket client
- **Server**: Backend service managing driver assignments and order flow
- **Database**: Persistent storage for driver states and assignments

## Connection Flow

### 1. Initial Connection
```
Driver App → Server: WebSocket Connection Request
Server → Driver App: Connection Acknowledged
```

### 2. Driver Authentication
```
Driver App → Server: {
  "type": "DRIVER_AUTH",
  "driverId": "unique_driver_id",
  "authToken": "jwt_token"
}

Server → Driver App: {
  "type": "AUTH_SUCCESS",
  "driverId": "unique_driver_id"
}
```

### 3. State Restoration
```
Server → Driver App: {
  "type": "DRIVER_STATE_RESTORE",
  "driverStatus": "available|on_assignment|offline",
  "currentAssignment": {
    "orderId": "12345",
    "phase": "assigned|enRoutePickup|readyForPickup|enRouteDelivery|delivered",
    "vendorAddress": "123 Restaurant St",
    "customerAddress": "456 Customer Ave",
    "payout": 15.50,
    "orderDetails": {...}
  }
}
```

## Message Types

### Driver → Server Messages

#### DRIVER_AUTH
**Purpose**: Authenticate the driver upon connection
```json
{
  "type": "DRIVER_AUTH",
  "driverId": "driver_12345",
  "authToken": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
}
```

#### DRIVER_STATUS_UPDATE
**Purpose**: Update driver availability status
```json
{
  "type": "DRIVER_STATUS_UPDATE",
  "status": "available|offline",
  "location": {
    "latitude": 40.7128,
    "longitude": -74.0060
  }
}
```

#### LOCATION_UPDATE
**Purpose**: Send real-time location during active deliveries
```json
{
  "type": "LOCATION_UPDATE",
  "location": {
    "latitude": 40.7128,
    "longitude": -74.0060
  },
  "timestamp": "2025-07-23T10:30:00Z"
}
```

#### ORDER_ACCEPT
**Purpose**: Accept an assigned order
```json
{
  "type": "ORDER_ACCEPT",
  "orderId": "order_67890"
}
```

#### ORDER_REJECT
**Purpose**: Reject an assigned order
```json
{
  "type": "ORDER_REJECT",
  "orderId": "order_67890",
  "reason": "too_far|busy|other"
}
```

#### ORDER_PICKUP_CONFIRM
**Purpose**: Confirm order has been picked up from restaurant
```json
{
  "type": "ORDER_PICKUP_CONFIRM",
  "orderId": "order_67890"
}
```

#### ORDER_DELIVERY_COMPLETE
**Purpose**: Complete delivery with confirmation code
```json
{
  "type": "ORDER_DELIVERY_COMPLETE",
  "orderId": "order_67890",
  "completionCode": "1234"
}
```

### Server → Driver Messages

#### AUTH_SUCCESS
**Purpose**: Confirm successful authentication
```json
{
  "type": "AUTH_SUCCESS",
  "driverId": "driver_12345",
  "message": "Authentication successful"
}
```

#### AUTH_FAILURE
**Purpose**: Indicate authentication failure
```json
{
  "type": "AUTH_FAILURE",
  "reason": "invalid_token|expired_token|driver_not_found",
  "message": "Authentication failed: Invalid token"
}
```

#### DRIVER_STATE_RESTORE
**Purpose**: Restore driver state after connection/reconnection
```json
{
  "type": "DRIVER_STATE_RESTORE",
  "driverStatus": "on_assignment",
  "currentAssignment": {
    "orderId": "order_67890",
    "phase": "enRoutePickup",
    "vendorAddress": "123 Restaurant St, City, State",
    "customerAddress": "456 Customer Ave, City, State",
    "payout": 15.50,
    "orderDetails": {
      "items": ["Pizza Margherita", "Coke"],
      "specialInstructions": "Ring doorbell twice"
    }
  }
}
```

#### ORDER_ASSIGNMENT_REQUEST
**Purpose**: Assign a new order to the driver
```json
{
  "type": "ORDER_ASSIGNMENT_REQUEST",
  "orderId": "order_67890",
  "vendorAddress": "123 Restaurant St, City, State",
  "customerAddress": "456 Customer Ave, City, State",
  "payout": 15.50,
  "estimatedDistance": 2.3,
  "estimatedTime": 25,
  "orderDetails": {
    "items": ["Pizza Margherita", "Coke"],
    "specialInstructions": "Ring doorbell twice"
  },
  "timeoutSeconds": 30
}
```

#### ORDER_ASSIGNMENT_TIMEOUT
**Purpose**: Notify that assignment request has timed out
```json
{
  "type": "ORDER_ASSIGNMENT_TIMEOUT",
  "orderId": "order_67890",
  "message": "Assignment request timed out"
}
```

#### ORDER_READY_FOR_PICKUP
**Purpose**: Notify that restaurant has prepared the order
```json
{
  "type": "ORDER_READY_FOR_PICKUP",
  "orderId": "order_67890",
  "message": "Order is ready for pickup"
}
```

#### ASSIGNMENT_UPDATE
**Purpose**: Update assignment phase or details
```json
{
  "type": "ASSIGNMENT_UPDATE",
  "orderId": "order_67890",
  "phase": "enRouteDelivery",
  "message": "Assignment phase updated"
}
```

#### ORDER_CANCELLED
**Purpose**: Notify that order has been cancelled
```json
{
  "type": "ORDER_CANCELLED",
  "orderId": "order_67890",
  "reason": "customer_cancel|restaurant_unavailable|system_error",
  "message": "Order has been cancelled"
}
```

#### ERROR
**Purpose**: Communicate errors to the driver
```json
{
  "type": "ERROR",
  "code": "INVALID_ORDER|ALREADY_ASSIGNED|DRIVER_UNAVAILABLE",
  "message": "Error description",
  "details": {...}
}
```

## 4-Phase Delivery Flow

### Phase 1: Initial Connection & Status Check
**Duration**: Ongoing while driver is online
**Purpose**: Maintain connection and driver availability

```mermaid
sequenceDiagram
    Driver->>Server: DRIVER_AUTH
    Server->>Driver: AUTH_SUCCESS
    Server->>Driver: DRIVER_STATE_RESTORE
    Driver->>Server: DRIVER_STATUS_UPDATE (available)
```

**What Happens**:
1. Driver connects and authenticates
2. Server restores any existing assignment state
3. Driver sets status to "available" if no active assignment
4. Location updates start (every 30 seconds when available)

### Phase 2: Order Assignment Cycle
**Duration**: 30 seconds (timeout)
**Purpose**: Assign available orders to online drivers

```mermaid
sequenceDiagram
    Server->>Driver: ORDER_ASSIGNMENT_REQUEST
    Driver->>Server: ORDER_ACCEPT
    Server->>Driver: ASSIGNMENT_UPDATE (assigned → enRoutePickup)
```

**What Happens**:
1. Server sends assignment request with order details
2. Driver has 30 seconds to accept or reject
3. On acceptance: Assignment created, driver status becomes "on_assignment"
4. On rejection/timeout: Order offered to next available driver
5. Location updates increase to every 15 seconds

### Phase 3: En Route to Restaurant & Pickup
**Duration**: Variable (until pickup confirmed)
**Purpose**: Navigate to restaurant and collect order

```mermaid
sequenceDiagram
    Note over Driver,Server: Phase: enRoutePickup
    Driver->>Server: LOCATION_UPDATE (every 15s)
    Server->>Driver: ORDER_READY_FOR_PICKUP
    Note over Driver,Server: Phase: readyForPickup
    Driver->>Server: ORDER_PICKUP_CONFIRM
    Server->>Driver: ASSIGNMENT_UPDATE (readyForPickup → enRouteDelivery)
```

**What Happens**:
1. Driver navigates to restaurant (phase: `enRoutePickup`)
2. Regular location updates (every 15 seconds)
3. Restaurant marks order ready (phase: `readyForPickup`)
4. Driver confirms pickup (phase: `enRouteDelivery`)
5. Location updates continue at 15-second intervals

### Phase 4: En Route to Customer & Delivery
**Duration**: Variable (until delivery completed)
**Purpose**: Navigate to customer and complete delivery

```mermaid
sequenceDiagram
    Note over Driver,Server: Phase: enRouteDelivery
    Driver->>Server: LOCATION_UPDATE (every 15s)
    Driver->>Server: ORDER_DELIVERY_COMPLETE
    Server->>Driver: ASSIGNMENT_UPDATE (delivered)
    Note over Driver,Server: Assignment completed, driver available
```

**What Happens**:
1. Driver navigates to customer (phase: `enRouteDelivery`)
2. Continued location updates (every 15 seconds)
3. Driver completes delivery with confirmation code
4. Assignment marked as delivered and cleared
5. Driver status returns to "available"
6. Location updates return to 30-second intervals

## Driver Status Management

### Status Types
- **`offline`**: Driver not available for assignments
- **`available`**: Driver online and ready for new assignments
- **`on_assignment`**: Driver has an active delivery assignment

### Status Transitions
```
offline ↔ available ↔ on_assignment
```

### Location Update Intervals
- **Offline**: No location updates
- **Available**: Every 30 seconds
- **On Assignment**: Every 15 seconds

## Assignment Management

### Assignment Phases
```
assigned → enRoutePickup → readyForPickup → enRouteDelivery → delivered
```

### Assignment Data Structure
```typescript
interface CurrentAssignment {
  orderId: string;
  phase: AssignmentPhase;
  vendorAddress: string;
  customerAddress: string;
  payout: number;
  orderDetails: any;
  assignedAt: Date;
}
```

### State Persistence
- Server maintains authoritative assignment state
- Client syncs with server on reconnection
- No local state persistence required on client

## Error Handling

### Connection Errors
- **Auto-reconnection**: Exponential backoff (1s, 2s, 4s, 8s, max 30s)
- **State recovery**: Automatic via `DRIVER_STATE_RESTORE`
- **UI feedback**: Connection status indicators

### Message Errors
- **Invalid messages**: Server responds with `ERROR` type
- **Timeout handling**: Assignment requests auto-timeout
- **Retry logic**: Critical messages (auth, assignment responses) include retry

### Assignment Errors
- **Order cancellation**: Server notifies via `ORDER_CANCELLED`
- **System errors**: Graceful fallback to previous state
- **Recovery**: Driver can return to available status

## Implementation Details

### Client-Side (Flutter)
```dart
// Key components
class WsService {
  // Connection management
  void connect();
  void disconnect();
  
  // Message sending
  Future<void> sendDriverAuth(String driverId, String token);
  Future<void> acceptOrder(String orderId);
  Future<void> rejectOrder(String orderId, String reason);
  
  // State streams
  Stream<Map<String, dynamic>> get orderAssignmentStream;
  Stream<DriverStatus> get driverStatusStream;
  Stream<WebSocketState> get stateStream;
}
```

### Message Flow Examples

#### Successful Order Assignment
```
1. Server → Driver: ORDER_ASSIGNMENT_REQUEST
2. Driver → Server: ORDER_ACCEPT
3. Server → Driver: ASSIGNMENT_UPDATE (phase: enRoutePickup)
4. Driver → Server: LOCATION_UPDATE (repeated)
5. Server → Driver: ORDER_READY_FOR_PICKUP
6. Driver → Server: ORDER_PICKUP_CONFIRM
7. Server → Driver: ASSIGNMENT_UPDATE (phase: enRouteDelivery)
8. Driver → Server: ORDER_DELIVERY_COMPLETE
9. Server → Driver: ASSIGNMENT_UPDATE (phase: delivered)
```

#### Connection Recovery
```
1. Connection lost
2. Auto-reconnection attempts
3. Connection restored
4. Driver → Server: DRIVER_AUTH
5. Server → Driver: DRIVER_STATE_RESTORE
6. Resume from previous state
```

### Key Implementation Features
- **Reactive UI**: Real-time updates via Dart Streams
- **Automatic Recovery**: No manual intervention required
- **Comprehensive Logging**: Full message tracing for debugging
- **Graceful Degradation**: Fallback behaviors for edge cases

## Testing the Protocol

### Manual Testing Scenarios
1. **Normal Flow**: Complete order from assignment to delivery
2. **Rejection Flow**: Reject assignment and return to available
3. **Connection Loss**: Disconnect during different phases
4. **Order Cancellation**: Handle cancellation at various stages
5. **Multiple Assignments**: Rapid assignment requests

### Key Metrics to Monitor
- Connection stability and reconnection success rate
- Message delivery confirmation
- State synchronization accuracy
- Assignment completion rates
- Error recovery effectiveness

## Troubleshooting

### Common Issues
1. **Authentication Failures**: Check token validity and expiration
2. **State Desync**: Verify DRIVER_STATE_RESTORE handling
3. **Location Updates**: Ensure proper interval management
4. **Assignment Timeouts**: Check network connectivity and response times

### Debug Tools
- WebSocket connection status monitoring
- Message logging and tracing
- State transition verification
- Performance metrics tracking
