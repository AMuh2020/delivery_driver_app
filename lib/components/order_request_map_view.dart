import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';
import 'package:delivery_driver_app/services/location_service.dart';
import 'dart:async';

class OrderRequestMapView extends StatefulWidget {
  final OrderAssignmentRequest orderRequest;

  const OrderRequestMapView({
    super.key,
    required this.orderRequest,
  });

  @override
  State<OrderRequestMapView> createState() => _OrderRequestMapViewState();
}

class _OrderRequestMapViewState extends State<OrderRequestMapView> {
  GoogleMapController? _mapController;
  final LocationService _locationService = LocationService();
  
  LatLng? _driverLocation;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  Future<void> _initializeMap() async {
    try {
      final position = await _locationService.getCurrentLocation();
      final driverLocation = LatLng(position.latitude, position.longitude);
      
      if (mounted) {
        setState(() {
          _driverLocation = driverLocation;
        });
        _updateMarkers();
      }
    } catch (e) {
      print('Error getting driver location for order dialog: $e');
      // Use a default location if we can't get the current one
      if (mounted) {
        setState(() {
          _driverLocation = const LatLng(37.7749, -122.4194); // Default to SF
        });
        _updateMarkers();
      }
    }
  }

  void _updateMarkers() {
    if (_driverLocation == null) return;

    Set<Marker> newMarkers = {};

    // Add driver marker (blue)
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

    // Add restaurant marker (orange)
    final restaurantLocation = widget.orderRequest.restaurantAddress.location;
    newMarkers.add(
      Marker(
        markerId: const MarkerId('restaurant'),
        position: restaurantLocation,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(
          title: widget.orderRequest.restaurantName,
          snippet: 'Pickup Location',
        ),
      ),
    );

    // Add customer marker (red)
    final customerLocation = widget.orderRequest.customerAddress.location;
    newMarkers.add(
      Marker(
        markerId: const MarkerId('customer'),
        position: customerLocation,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(
          title: 'Customer Location',
          snippet: 'Delivery Destination',
        ),
      ),
    );

    if (mounted) {
      setState(() {
        _markers = newMarkers;
      });
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    
    // Fit all markers in view
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitMarkersInView();
    });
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
        150.0, // padding
      ),
    );
  }

  LatLng _getInitialCameraPosition() {
    if (_driverLocation != null) {
      return _driverLocation!;
    }
    // Default position
    return const LatLng(37.7749, -122.4194);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: _getInitialCameraPosition(),
                zoom: 12,
              ),
              markers: _markers,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              tiltGesturesEnabled: false,
              rotateGesturesEnabled: false,
            ),
            
            // Legend overlay
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, color: Colors.blue, size: 12),
                    SizedBox(width: 4),
                    Text('You', style: TextStyle(fontSize: 10)),
                    SizedBox(width: 8),
                    Icon(Icons.circle, color: Colors.orange, size: 12),
                    SizedBox(width: 4),
                    Text('Pickup', style: TextStyle(fontSize: 10)),
                    SizedBox(width: 8),
                    Icon(Icons.circle, color: Colors.red, size: 12),
                    SizedBox(width: 4),
                    Text('Delivery', style: TextStyle(fontSize: 10)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
