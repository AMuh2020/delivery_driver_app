import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:delivery_driver_app/controllers/home_controller.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';

class ActiveAssignmentCard extends StatelessWidget {
  final VoidCallback onCompleteDelivery;

  const ActiveAssignmentCard({
    super.key,
    required this.onCompleteDelivery,
  });

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeController>();
    final assignment = controller.currentAssignment;
    
    if (assignment == null) return const SizedBox.shrink();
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
                assignment.phase == AssignmentPhase.enRoutePickup ||
                assignment.phase == AssignmentPhase.readyForPickup
                    ? Icons.restaurant 
                    : Icons.local_shipping,
                color: Colors.blue,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                _getPhaseDisplayText(assignment.phase),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getPhaseColor(assignment.phase),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getPhaseLabel(assignment.phase),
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
          _buildOrderDetailRow('Order ID', assignment.orderId),
          _buildOrderDetailRow('Restaurant', assignment.restaurantDetails.name),
          _buildOrderDetailRow('Restaurant Phone', assignment.restaurantDetails.phone),
          _buildOrderDetailRow('Pickup Location', assignment.restaurantDetails.address.fullAddress),
          _buildOrderDetailRow('Customer', assignment.customerDetails.name),
          _buildOrderDetailRow('Customer Phone', assignment.customerDetails.phone),
          _buildOrderDetailRow('Delivery Location', assignment.customerDetails.address.fullAddress),
          _buildOrderDetailRow('Delivery Fee', '\$${assignment.deliveryFee}'),
          
          const SizedBox(height: 16),
          
          // Action buttons
          _buildActionButtons(context, controller, assignment),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, HomeController controller, CurrentAssignment assignment) {
    return Row(
      children: [
        if (assignment.phase == AssignmentPhase.enRoutePickup)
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
        
        if (assignment.phase == AssignmentPhase.readyForPickup)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => controller.confirmPickup(),
              icon: const Icon(Icons.check_circle),
              label: const Text('Mark as Picked Up'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        
        if (assignment.phase == AssignmentPhase.enRouteDelivery)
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
    );
  }

  Widget _buildOrderDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getPhaseDisplayText(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return 'Order Assigned';
      case AssignmentPhase.enRoutePickup:
        return 'En Route to Restaurant';
      case AssignmentPhase.readyForPickup:
        return 'Order Ready for Pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'En Route to Customer';
      case AssignmentPhase.delivered:
        return 'Delivered';
    }
  }

  String _getPhaseLabel(AssignmentPhase phase) {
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

  Color _getPhaseColor(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
        return Colors.purple;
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
