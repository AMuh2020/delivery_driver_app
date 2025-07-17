import 'package:delivery_driver_app/models/order.dart';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/ws_service.dart';

class ActiveOrderCard extends StatelessWidget {
  final Order order;
  final DriverState driverState;
  final VoidCallback onCompleteDelivery;
  final VoidCallback? onMarkPickedUp;
  
  const ActiveOrderCard({
    super.key,
    required this.order,
    required this.driverState,
    required this.onCompleteDelivery,
    this.onMarkPickedUp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status header
          Row(
            children: [
              Icon(
                driverState == DriverState.enRoutePickup 
                    ? Icons.restaurant 
                    : driverState == DriverState.orderReadyForPickup
                        ? Icons.restaurant_menu
                        : Icons.local_shipping,
                color: Colors.blue,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                _getStatusText(driverState),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(driverState),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusLabel(driverState),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Order details
          _buildOrderDetailRow('Order ID', order.id),
          _buildOrderDetailRow('Restaurant', order.restaurantName),
          _buildOrderDetailRow('Customer', order.customerName),
          _buildOrderDetailRow('Pickup Location', order.pickupAddress),
          _buildOrderDetailRow('Delivery Location', order.deliveryAddress),
          
          if (order.specialInstructions != null && 
              order.specialInstructions.toString().isNotEmpty)
            _buildOrderDetailRow('Instructions', order.specialInstructions!),
          
          const SizedBox(height: 16),
          
          // Action buttons
          Row(
            children: [
              if (driverState == DriverState.enRoutePickup)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: null, // Disabled until order is ready
                    icon: const Icon(Icons.schedule),
                    label: const Text('Waiting for Order Ready...'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              
              if (driverState == DriverState.orderReadyForPickup)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onMarkPickedUp,
                    icon: const Icon(Icons.check_circle),
                    label: const Text('Mark as Picked Up'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              
              if (driverState == DriverState.enRouteDelivery)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onCompleteDelivery,
                    icon: const Icon(Icons.delivery_dining),
                    label: const Text('Complete Delivery'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getStatusText(DriverState state) {
    switch (state) {
      case DriverState.enRoutePickup:
        return 'En Route to Pickup';
      case DriverState.orderReadyForPickup:
        return 'Order Ready for Pickup';
      case DriverState.enRouteDelivery:
        return 'En Route to Delivery';
      default:
        return 'Active Order';
    }
  }

  String _getStatusLabel(DriverState state) {
    switch (state) {
      case DriverState.enRoutePickup:
        return 'PICKUP';
      case DriverState.orderReadyForPickup:
        return 'READY';
      case DriverState.enRouteDelivery:
        return 'DELIVERY';
      default:
        return 'ACTIVE';
    }
  }

  Color _getStatusColor(DriverState state) {
    switch (state) {
      case DriverState.enRoutePickup:
        return Colors.orange;
      case DriverState.orderReadyForPickup:
        return Colors.blue;
      case DriverState.enRouteDelivery:
        return Colors.green;
      default:
        return Colors.blue;
    }
  }
}
