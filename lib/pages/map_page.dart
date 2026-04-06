import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:delivery_driver_app/controllers/map_controller.dart';
import 'package:delivery_driver_app/controllers/home_controller.dart';
import 'package:delivery_driver_app/utils/app_theme.dart';

class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mapController = context.watch<MapController>();
    final homeController = context.watch<HomeController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: LatLng(0, 0),
              zoom: 2,
            ),
            onMapCreated: mapController.onMapCreated,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            markers: mapController.markers,
            polylines: mapController.polylines,
            style: isDark ? _darkMapStyle : null,
          ),
          _buildFloatingSearchState(context, homeController),
          _buildMapControls(context, mapController),
        ],
      ),
    );
  }

  Widget _buildFloatingSearchState(BuildContext context, HomeController controller) {
    if (controller.currentAssignment != null) return const SizedBox.shrink();
    
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: AppTheme.premiumCardDecoration(context),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: controller.isOnline ? AppColors.success : Colors.grey,
                shape: BoxShape.circle,
                boxShadow: [
                  if (controller.isOnline)
                    BoxShadow(color: AppColors.success.withOpacity(0.4), blurRadius: 4, spreadRadius: 2),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              controller.isOnline ? 'Online - Searching for orders' : 'Offline - Map only',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapControls(BuildContext context, MapController controller) {
    return Positioned(
      bottom: 24,
      right: 16,
      child: Column(
        children: [
          FloatingActionButton.small(
            onPressed: () {},
            heroTag: 'recenter',
            child: const Icon(Icons.my_location_rounded),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            onPressed: () {},
            heroTag: 'layers',
            child: const Icon(Icons.layers_rounded),
          ),
        ],
      ),
    );
  }

  final String _darkMapStyle = '[{"elementType": "geometry","stylers": [{"color": "#242f3e"}]},{"elementType": "labels.text.fill","stylers": [{"color": "#746855"}]},{"elementType": "labels.text.stroke","stylers": [{"color": "#242f3e"}]}]';
}
