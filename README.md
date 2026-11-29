# Gbewa — Delivery Driver App

> **Status: Archived & Open-Sourced.** Gbewa is no longer under active development. The backend (`amalgbewa.com`), Firebase project, and Google Maps keys have been deactivated. This repository is published as-is as a technical writeup and honest artifact of a 300+ hour software engineering and startup journey.

**Gbewa** (*"bring it here"* in Yoruba) was a registered on-demand delivery business in Nigeria, built for **Ilorin** under `amalgbewa.com` (as `gbewa.com` was already taken by a seemingly inactive delivery app).

### The Gbewa Ecosystem
| Component | Stack | Repository |
| :--- | :--- | :--- |
| **Driver App** *(this repo)* | Flutter (`Provider`, `go_router`, Google Maps, WebSockets, Background Service, FCM) | `<!-- TODO: add GitHub link -->` |
| **Customer App** | Flutter (`Provider`, `go_router`, Google Maps, WebSockets, Paystack WebView) | `<!-- TODO: add GitHub link -->` |
| **Backend API & Realtime** | Django, DRF, Channels (Daphne), Redis, PostGIS (hosted on GCP `e2-micro`) | `<!-- TODO: add GitHub link -->` |
| **Website & Restaurant Dashboard** | Next.js, React Query, Tailwind CSS, Firebase (hosted on Vercel) | `<!-- TODO: add GitHub link -->` |

---

## Story & Context

The Driver App was spun up on **July 8, 2025** during the peak of the summer 2025 push (10 hours/day, documented near-daily for ~100 days on Instagram) to make Gbewa a true end-to-end delivery platform with live GPS tracking and instant rider dispatch.

While building the driver app taught me more about real-time mobile systems than anything else in the project, the real-world operational side—recruiting, verifying, and retaining reliable riders in Ilorin—proved much harder than the engineering. After late 2025 (when even Nigeria's largest delivery provider's entry into Ilorin was short-lived) and as another project took off, Gbewa was wound down and open-sourced.

---

## Technical Writeup: Key Engineering Learnings

### 1. WebSockets: From a 900-Line Monolith to a Layered Realtime Stack
The driver app is the most WebSocket-heavy client in Gbewa. It has to maintain an always-on connection to receive **15-second timed order offers**, send **continuous GPS updates**, and stay synchronized with **server-driven order states**.

The git history captures the exact evolution of that architecture:
- **v1 (July 2025):** A single ~800–900 line `ws_service.dart` that mixed raw socket transport, JSON parsing, reconnection logic, and UI callbacks.
- **v2 — Server-driven state (`e42ae28`, `3cb7115`):** Refactored `OrderHandler` to stop guessing local state and treat the Django backend as the single source of truth for assignments, cancellations, and order progression.
- **v3 — Clean separation (`lib/services/ws/`):** Split the monolith into dedicated layers:
  - `ws_client.dart` — raw WebSocket transport, headers, and connection lifecycle
  - `ws_manager.dart` — reconnection, message routing, and stream multiplexing
  - `ws_bridge.dart` — clean interface between the socket layer and Flutter controllers
  - `ws_types.dart` — typed message/event definitions

*(See [`WEBSOCKET_COMMUNICATION_PROTOCOL.md`](WEBSOCKET_COMMUNICATION_PROTOCOL.md) for the full message schema.)*

### 2. Background Execution & Android Foreground Services
Drivers don't keep the app open in the foreground while navigating on a motorbike. Implementing `lib/services/background_service.dart` required learning Android's foreground service rules (`FOREGROUND_SERVICE_LOCATION`, `FOREGROUND_SERVICE_SPECIAL_USE`, `ACCESS_BACKGROUND_LOCATION`, `WAKE_LOCK`, and persistent notification channels) so GPS pings and WebSocket heartbeats survive screen locks.

### 3. State Machines & Driver Dispatch Flow
On the driver side, an assignment moves through a tight, time-sensitive loop:
1. **Online / Available** → Driver toggles availability; backend registers them in `driver_<user_id>` group.
2. **Offer Received (`ORDER_ASSIGNMENT_REQUEST`)** → Full-screen/overlay countdown dialog with pickup/dropoff map preview and payout. Driver has 15 seconds to accept or reject before the backend reassigns.
3. **Active Delivery** → Pickup confirmation → live GPS streaming to `order_<order_id>` → **4-digit delivery completion code** verification (`completion_code_dialog.dart`) to prevent fraudulent drop-offs and trigger driver/business payouts.

### 4. Driver Onboarding & KYC Flow
Built a multi-step registration pipeline (`lib/pages/auth/`): phone registration → OTP verification → personal details → KYC document collection → registration status tracking.

---

## Project Layout

```text
lib/
├── components/    # Active assignment cards, delivery map, order request overlays, completion code dialog
├── controllers/   # Home, Map, Orders, and Settings ChangeNotifier controllers
├── models/        # Order, BusinessDetails, CurrentAssignment, OrderAssignmentRequest, UserProfile
├── navigation/    # Declarative routing via go_router
├── pages/         # Home, Map, Orders, Delivery History, Settings, Profile, multi-step Auth/KYC
├── providers/     # AuthProvider & RegistrationProvider
├── services/
│   ├── ws/        # Layered WebSocket stack (ws_client, ws_manager, ws_bridge, ws_types)
│   └── ...        # BackgroundService, LocationService, FcmMessageService, REST API services
└── utils/         # AppTheme, AuthUtils, GeneralUtils
```

---

## Running Locally (Reference Only)

All original Firebase and Google Maps keys have been scrubbed.

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Run against a local `deliveryapp_backend` instance:**
   ```bash
   flutter run --dart-define=API_HOST=127.0.0.1:8000 --dart-define=USE_HTTPS=false
   ```
3. **Add your own keys:**
   - **Google Maps API Key:** `android/app/src/main/AndroidManifest.xml` and `ios/Runner/AppDelegate.swift`
   - **Firebase:** Run `flutterfire configure` to regenerate `lib/firebase_options.dart`, `android/app/google-services.json`, and `ios/Runner/GoogleService-Info.plist`

---

## License

Released under the [MIT License](LICENSE).
