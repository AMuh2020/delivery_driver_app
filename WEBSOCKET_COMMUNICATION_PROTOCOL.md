# WebSocket Communication Protocol - Delivery Driver App

This document details the WebSocket communication protocol for the Delivery App.

## 📌 Global Message Structure

### Incoming (Client → Server)
Every message sent from the client must follow this structure:
```json
{
    "messageType": "TYPE_NAME",
    "payload": { ... },
    "requestId": "unique_request_id" // Recommended for tracking acknowledgments
}
```

### Outgoing (Server → Client)
The server responds with standard acknowledgments or specific data updates:

#### **Standard Acknowledgments**
- **`ACK_SUCCESS`**: Confirms a request was processed.
- **`ACK_ERROR`**: Indicates a failure in processing.

**Example:**
```json
{
    "messageType": "ACK_SUCCESS",
    "payload": {
        "originalRequestId": "req_123",
        "message": "Action completed"
    }
}
```

---

## 🚴 Driver WebSocket API
**Endpoint**: `ws/driver/`
**Auth**: Header `Authorization: Token <key>`

### **1. Incoming Messages (Client → Server)**

| Message Type | Payload Fields | Description |
|--------------|----------------|-------------|
| `DRIVER_LOCATION_UPDATE` | `latitude`, `longitude` | Updates driver's current position and broadcasts to customers. |
| `DRIVER_ACCEPT_ORDER` | `orderId` | Accepts an assigned order. Triggers `ORDER_ACCEPTED_DETAILS`. |
| `DRIVER_REJECT_ORDER` | `orderId`, `reason` (opt) | Rejects an assigned order. |
| `DRIVER_ORDER_PICKUP` | `orderId` | Confirms order has been picked up from the business. |
| `DRIVER_DELIVERY_COMPLETE` | `orderId`, `confirmationCode` | Completes the delivery using the customer's code. |
| `DRIVER_STATUS_UPDATE` | `status` (`AVAILABLE` or `OFFLINE`) | Manually changes driver's availability. |

### **2. Outgoing Messages (Server → Client)**

| Message Type | Payload Details | Trigger |
|--------------|-----------------|---------|
| `DRIVER_STATUS_RESTORE` | `status`, `phase`, `payload` (Order Details) | Sent on connection if a driver is mid-order. |
| `ORDER_ASSIGNMENT_REQUEST` | Full order data, payout, estimates. | Sent when a new order is assigned to the driver. |
| `ORDER_ACCEPTED_DETAILS` | Full order, customer, and business details. | Sent immediately after a driver accepts an order. |
| `ORDER_READY_FOR_PICKUP` | `orderId`, `businessName`, etc. | Sent when the business marks an order as ready. |
| `DRIVER_STATUS_UPDATE` | `driverId`, `status`, `phase` (opt) | Sent whenever status or assignment phase changes. |
| `DRIVER_FORCE_OFFLINE` | `reason` | Administrative force-disconnect. |

---

## 🔄 Delivery Flow

The delivery process follows a 4-phase flow managed by the server and client:

### Phase 1: Connection & Restoration
Upon connecting to `ws/driver/` with a valid token, the server checks the driver's state. If the driver was mid-order, the server sends `DRIVER_STATUS_RESTORE` with the current order details and phase.

### Phase 2: Order Assignment
When an order is available, the server sends `ORDER_ASSIGNMENT_REQUEST`. The driver must respond with `DRIVER_ACCEPT_ORDER` or `DRIVER_REJECT_ORDER`.
Upon acceptance, the server sends `ORDER_ACCEPTED_DETAILS`.

### Phase 3: Pickup
The driver navigates to the business. When the business marks the order as ready, the server sends `ORDER_READY_FOR_PICKUP`.
The driver confirms pickup by sending `DRIVER_ORDER_PICKUP`.

### Phase 4: Delivery
The driver navigates to the customer and completes the delivery by sending `DRIVER_DELIVERY_COMPLETE` along with the customer's confirmation code.
Upon successful completion, the driver status returns to `AVAILABLE`.

---

## 📡 Connection Management

### Reconnection Logic
The client implements automatic reconnection with exponential backoff if the connection is lost.

### Heartbeat
The client sends a `PING` message every 30 seconds to maintain the connection. The server responds with `PONG`.

**Ping Structure:**
```json
{
    "messageType": "PING",
    "payload": {
        "timestamp": "2024-05-20T10:30:00Z"
    },
    "requestId": "ping_123"
}
```
