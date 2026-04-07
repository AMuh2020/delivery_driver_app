import 'package:delivery_driver_app/models/order.dart';
import 'package:flutter/material.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';

class ActiveOrderCard extends StatelessWidget {
  final Order order;
  final AssignmentPhase? assignmentPhase;
  final VoidCallback onCompleteDelivery;
  final VoidCallback? onMarkPickedUp;
  
  const ActiveOrderCard({
    super.key,
    required this.order,
    required this.assignmentPhase,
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
                assignmentPhase == AssignmentPhase.enRoutePickup 
                    ? Icons.restaurant 
                    : assignmentPhase == AssignmentPhase.readyForPickup
                        ? Icons.restaurant_menu
                        : Icons.local_shipping,
                color: Colors.blue,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                _getStatusText(assignmentPhase),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(assignmentPhase),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusLabel(assignmentPhase),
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
          _buildOrderDetailRow('Order ID', order.id.toString()),
          _buildOrderDetailRow('Business', order.business.name),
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
              if (assignmentPhase == AssignmentPhase.enRoutePickup)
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
              
              if (assignmentPhase == AssignmentPhase.readyForPickup)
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
              
              if (assignmentPhase == AssignmentPhase.enRouteDelivery)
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

  String _getStatusText(AssignmentPhase? phase) {
    if (phase == null) return 'Active Order';
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'Order Assigned';
      case AssignmentPhase.enRoutePickup:
        return 'En Route to Pickup';
      case AssignmentPhase.readyForPickup:
        return 'Order Ready for Pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'En Route to Delivery';
      case AssignmentPhase.delivered:
        return 'Delivered';
    }
  }

  String _getStatusLabel(AssignmentPhase? phase) {
    if (phase == null) return 'ACTIVE';
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'ASSIGNED';
      case AssignmentPhase.enRoutePickup:
        return 'PICKUP';
      case AssignmentPhase.readyForPickup:
        return 'READY';
      case AssignmentPhase.enRouteDelivery:
        return 'DELIVERY';
      case AssignmentPhase.delivered:
        return 'DELIVERED';
    }
  }

  Color _getStatusColor(AssignmentPhase? phase) {
    if (phase == null) return Colors.blue;
    switch (phase) {
      case AssignmentPhase.assigned:
        return Colors.blue;
      case AssignmentPhase.enRoutePickup:
        return Colors.orange;
      case AssignmentPhase.readyForPickup:
        return Colors.blue;
      case AssignmentPhase.enRouteDelivery:
        return Colors.green;
      case AssignmentPhase.delivered:
        return Colors.grey;
    }
  }
}
