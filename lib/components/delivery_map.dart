import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';
import 'package:delivery_driver_app/services/location_service.dart';
import 'dart:async';

class DeliveryMap extends StatefulWidget {
  final CurrentAssignment? currentAssignment;
  final OrderAssignmentRequest? orderRequest;
  final double height;

  const DeliveryMap({
    super.key,
    this.currentAssignment,
    this.orderRequest,
    this.height = 300,
  });

  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> {
  GoogleMapController? _mapController;
  final LocationService _locationService = LocationService();
  
  LatLng? _driverLocation;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  
  Timer? _locationTimer;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(DeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentAssignment != widget.currentAssignment ||
        oldWidget.orderRequest != widget.orderRequest) {
      _updateMarkersAndPolylines();
    }
  }

  Future<void> _initializeMap() async {
    await _updateDriverLocation();
    _startLocationTracking();
  }

  void _startLocationTracking() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _updateDriverLocation();
      }
    });
  }

  Future<void> _updateDriverLocation() async {
    try {
      final position = await _locationService.getCurrentLocation();
      final newLocation = LatLng(position.latitude, position.longitude);
      
      if (mounted) {
        setState(() {
          _driverLocation = newLocation;
        });
        
        _updateMarkersAndPolylines();
        
        // Move camera to driver location if map is ready
        if (_isMapReady && _mapController != null) {
          _mapController!.animateCamera(
            CameraUpdate.newLatLng(newLocation),
          );
        }
      }
    } catch (e) {
      print('Error getting driver location: $e');
    }
  }

  void _updateMarkersAndPolylines() {
    if (_driverLocation == null) return;

    Set<Marker> newMarkers = {};
    Set<Polyline> newPolylines = {};

    // Add driver marker
    newMarkers.add(
      Marker(
        markerId: const MarkerId('driver'),
        position: _driverLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        infoWindow: const InfoWindow(
          title: 'Your Location',
          snippet: 'Driver',
        ),
      ),
    );

    // Handle order request markers (priority over current assignment)
    if (widget.orderRequest != null) {
      final orderRequest = widget.orderRequest!;
      final restaurantLocation = orderRequest.restaurantAddress.location;
      final customerLocation = orderRequest.customerAddress.location;

      // Add restaurant marker with special styling for order request
      newMarkers.add(
        Marker(
          markerId: const MarkerId('order_restaurant'),
          position: restaurantLocation,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          infoWindow: InfoWindow(
            title: '📍 ${orderRequest.restaurantName}',
            snippet: 'Pickup - Order Request',
          ),
        ),
      );

      // Add customer marker with special styling for order request
      newMarkers.add(
        Marker(
          markerId: const MarkerId('order_customer'),
          position: customerLocation,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: const InfoWindow(
            title: '🏠 Customer Location',
            snippet: 'Delivery - Order Request',
          ),
        ),
      );

      // Add dashed lines to both locations for order request
      newPolylines.add(
        Polyline(
          polylineId: const PolylineId('order_pickup_route'),
          points: [_driverLocation!, restaurantLocation],
          color: Colors.orange,
          width: 3,
          patterns: [PatternItem.dash(8), PatternItem.gap(4)],
        ),
      );

      newPolylines.add(
        Polyline(
          polylineId: const PolylineId('order_delivery_route'),
          points: [restaurantLocation, customerLocation],
          color: Colors.red,
          width: 3,
          patterns: [PatternItem.dash(8), PatternItem.gap(4)],
        ),
      );
    }
    // Handle current assignment markers (when no order request)
    else if (widget.currentAssignment != null) {
      final assignment = widget.currentAssignment!;
      final restaurantLocation = assignment.restaurantDetails.address.location;
      final customerLocation = assignment.customerDetails.address.location;

      // Add restaurant marker
      newMarkers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: restaurantLocation,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          infoWindow: InfoWindow(
            title: assignment.restaurantDetails.name,
            snippet: 'Pickup Location',
          ),
        ),
      );

      // Add customer marker
      newMarkers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: customerLocation,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: assignment.customerDetails.name,
            snippet: 'Delivery Location',
          ),
        ),
      );

      // Add route line based on delivery phase
      LatLng targetLocation;
      Color lineColor;
      
      switch (assignment.phase) {
        case AssignmentPhase.assigned:
        case AssignmentPhase.enRoutePickup:
        case AssignmentPhase.readyForPickup:
          targetLocation = restaurantLocation;
          lineColor = Colors.orange;
          break;
        case AssignmentPhase.enRouteDelivery:
          targetLocation = customerLocation;
          lineColor = Colors.red;
          break;
        case AssignmentPhase.delivered:
          targetLocation = customerLocation;
          lineColor = Colors.green;
          break;
      }

      // Create polyline from driver to target
      newPolylines.add(
        Polyline(
          polylineId: const PolylineId('route'),
          points: [_driverLocation!, targetLocation],
          color: lineColor,
          width: 4,
          patterns: assignment.phase == AssignmentPhase.delivered 
              ? [PatternItem.dash(10), PatternItem.gap(5)]
              : [],
        ),
      );
    }

    if (mounted) {
      setState(() {
        _markers = newMarkers;
        _polylines = newPolylines;
      });
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _isMapReady = true;
    
    // Set initial camera position
    if (_driverLocation != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(_driverLocation!, 15),
      );
    }
  }

  LatLng _getInitialCameraPosition() {
    if (_driverLocation != null) {
      return _driverLocation!;
    }
    // Default to a reasonable location (you can change this)
    return const LatLng(37.7749, -122.4194); // San Francisco
  }

  void _fitMarkersInView() {
    if (_mapController == null || _markers.isEmpty) return;

    List<LatLng> positions = _markers.map((marker) => marker.position).toList();
    
    if (positions.length == 1) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(positions.first, 15),
      );
      return;
    }

    double minLat = positions.first.latitude;
    double maxLat = positions.first.latitude;
    double minLng = positions.first.longitude;
    double maxLng = positions.first.longitude;

    for (LatLng position in positions) {
      minLat = minLat < position.latitude ? minLat : position.latitude;
      maxLat = maxLat > position.latitude ? maxLat : position.latitude;
      minLng = minLng < position.longitude ? minLng : position.longitude;
      maxLng = maxLng > position.longitude ? maxLng : position.longitude;
    }

    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        100.0, // padding
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: _getInitialCameraPosition(),
                zoom: 15,
              ),
              markers: _markers,
              polylines: _polylines,
              myLocationEnabled: false, // We handle this manually
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
            ),
            
            // Map controls
            Positioned(
              top: 12,
              right: 12,
              child: Column(
                children: [
                  // Fit markers button (show if there's an assignment or order request)
                  if (widget.currentAssignment != null || widget.orderRequest != null)
                    FloatingActionButton(
                      mini: true,
                      backgroundColor: Colors.white,
                      onPressed: _fitMarkersInView,
                      child: const Icon(Icons.fit_screen, color: Colors.grey),
                    ),
                  const SizedBox(height: 8),
                  
                  // My location button
                  FloatingActionButton(
                    mini: true,
                    backgroundColor: Colors.white,
                    onPressed: () {
                      if (_driverLocation != null && _mapController != null) {
                        _mapController!.animateCamera(
                          CameraUpdate.newLatLngZoom(_driverLocation!, 15),
                        );
                      }
                    },
                    child: const Icon(Icons.my_location, color: Colors.blue),
                  ),
                ],
              ),
            ),
            
            // Phase indicator
            if (widget.orderRequest != null || widget.currentAssignment != null)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getPhaseColor().withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _getPhaseText(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _getPhaseColor() {
    // Order request takes priority
    if (widget.orderRequest != null) return Colors.orange;
    
    if (widget.currentAssignment == null) return Colors.blue;
    
    switch (widget.currentAssignment!.phase) {
      case AssignmentPhase.assigned:
      case AssignmentPhase.enRoutePickup:
      case AssignmentPhase.readyForPickup:
        return Colors.orange;
      case AssignmentPhase.enRouteDelivery:
        return Colors.red;
      case AssignmentPhase.delivered:
        return Colors.green;
    }
  }

  String _getPhaseText() {
    // Order request takes priority
    if (widget.orderRequest != null) return 'Order Request';
    
    if (widget.currentAssignment == null) return 'Standby';
    
    switch (widget.currentAssignment!.phase) {
      case AssignmentPhase.assigned:
        return 'Go to Restaurant';
      case AssignmentPhase.enRoutePickup:
        return 'En Route to Pickup';
      case AssignmentPhase.readyForPickup:
        return 'Ready for Pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'En Route to Customer';
      case AssignmentPhase.delivered:
        return 'Delivered';
    }
  }
}
