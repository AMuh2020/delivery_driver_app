import 'package:flutter/material.dart';
import 'package:delivery_driver_app/components/delivery_map.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';
import 'package:delivery_driver_app/models/customer_details.dart';
import 'package:delivery_driver_app/models/restaurant_details.dart';
import 'package:delivery_driver_app/models/address_details.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapTestPage extends StatefulWidget {
  const MapTestPage({super.key});

  @override
  State<MapTestPage> createState() => _MapTestPageState();
}

class _MapTestPageState extends State<MapTestPage> {
  CurrentAssignment? _testAssignment;
  
  @override
  void initState() {
    super.initState();
    _createTestAssignment();
  }
  
  void _createTestAssignment() {
    _testAssignment = CurrentAssignment(
      orderId: 'test_order_123',
      phase: AssignmentPhase.enRoutePickup,
      deliveryFee: '10.00',
      pickupTimeEstimate: '5 mins',
      deliveryTimeEstimate: '15 mins',
      customerDetails: CustomerDetails(
        name: 'John Doe',
        phone: '+1234567890',
        address: AddressDetails(
          street: '456 Customer Ave',
          city: 'Test City',
          state: 'TS',
          postalCode: '12345',
          location: const LatLng(37.7849, -122.4094), // Slightly offset from restaurant
        ),
      ),
      restaurantDetails: RestaurantDetails(
        name: 'Test Restaurant',
        phone: '+0987654321',
        address: AddressDetails(
          street: '123 Restaurant St',
          city: 'Test City',
          state: 'TS',
          postalCode: '54321',
          location: const LatLng(37.7749, -122.4194), // San Francisco coordinates
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Map Test'),
        backgroundColor: Colors.blue,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Test controls
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _testAssignment = null;
                      });
                    },
                    child: const Text('No Assignment'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _createTestAssignment();
                      });
                    },
                    child: const Text('With Assignment'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Phase buttons
            if (_testAssignment != null) ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _testAssignment = _testAssignment!.copyWith(
                            phase: AssignmentPhase.enRoutePickup,
                          );
                        });
                      },
                      child: const Text('Pickup'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _testAssignment = _testAssignment!.copyWith(
                            phase: AssignmentPhase.enRouteDelivery,
                          );
                        });
                      },
                      child: const Text('Delivery'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            
            // Map
            Expanded(
              child: DeliveryMap(
                currentAssignment: _testAssignment,
              ),
            ),
            
            // Status info
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current Status:',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _testAssignment == null 
                        ? 'No active assignment - showing driver location only'
                        : 'Assignment: ${_testAssignment!.phase.name} - showing delivery route',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
