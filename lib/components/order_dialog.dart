import 'package:flutter/material.dart';
import 'package:delivery_driver_app/models/order.dart';

class OrderDialog extends StatelessWidget {
  final Order order;
  final int timeRemaining;
  final bool isProcessingOrder;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  
  const OrderDialog({
    super.key,
    required this.order,
    required this.timeRemaining,
    required this.isProcessingOrder,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Column(
        children: [
          // Timer countdown
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: timeRemaining <= 10 ? Colors.red : Colors.orange,
              borderRadius: BorderRadius.circular(50),
            ),
            child: Text(
              '$timeRemaining',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'New Order Available!',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildOrderDetailRow('Restaurant', order.restaurantName),
            _buildOrderDetailRow('Customer', order.customerName),
            _buildOrderDetailRow('Pickup', order.pickupAddress),
            _buildOrderDetailRow('Delivery', order.deliveryAddress),
            _buildOrderDetailRow('Delivery Fee', '\$${order.deliveryFee.toStringAsFixed(2)}'),
            
            if (order.specialInstructions != null)
              _buildOrderDetailRow('Instructions', order.specialInstructions!),
          ],
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: isProcessingOrder ? null : onDecline,
                icon: isProcessingOrder 
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.close),
                label: Text(isProcessingOrder ? 'Processing...' : 'Decline'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: isProcessingOrder ? null : onAccept,
                icon: isProcessingOrder 
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.check),
                label: Text(isProcessingOrder ? 'Processing...' : 'Accept'),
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
}
