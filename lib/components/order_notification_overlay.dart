import 'package:delivery_driver_app/models/order.dart';
import 'package:flutter/material.dart';

class OrderNotificationOverlay extends StatefulWidget {
  final Order? currentOrder;
  final int orderTimeRemaining; // in seconds
  final bool isProcessingOrder;
  final VoidCallback acceptOrder;
  final VoidCallback declineOrder;
  const OrderNotificationOverlay({
    super.key,
    required this.currentOrder,
    required this.orderTimeRemaining,
    required this.isProcessingOrder,
    required this.acceptOrder,
    required this.declineOrder,
  });

  @override
  State<OrderNotificationOverlay> createState() => _OrderNotificationOverlayState();
}

class _OrderNotificationOverlayState extends State<OrderNotificationOverlay> {
  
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

  @override
  Widget build(BuildContext context) {
    if (widget.currentOrder == null) return const SizedBox.shrink();

    return Container(
      color: Colors.black.withOpacity(0.8),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                spreadRadius: 2,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Timer countdown
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: widget.orderTimeRemaining <= 10 ? Colors.red : Colors.orange,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Text(
                  '${widget.orderTimeRemaining}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Order details
              Text(
                'New Order Available!',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              
              _buildOrderDetailRow('Restaurant', widget.currentOrder!.restaurantName),
              _buildOrderDetailRow('Customer', widget.currentOrder!.customerName),
              _buildOrderDetailRow('Pickup', widget.currentOrder!.pickupAddress),
              _buildOrderDetailRow('Delivery', widget.currentOrder!.deliveryAddress),
              _buildOrderDetailRow('Delivery Fee', '\$${widget.currentOrder!.deliveryFee.toStringAsFixed(2)}'),
              
              if (widget.currentOrder!.specialInstructions != null)
                _buildOrderDetailRow('Instructions', widget.currentOrder!.specialInstructions!),
              
              const SizedBox(height: 20),
              
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: widget.isProcessingOrder ? null : widget.declineOrder,
                      icon: widget.isProcessingOrder 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.close),
                      label: Text(widget.isProcessingOrder ? 'Processing...' : 'Decline'),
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
                      onPressed: widget.isProcessingOrder ? null : widget.acceptOrder,
                      icon: widget.isProcessingOrder 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.check),
                      label: Text(widget.isProcessingOrder ? 'Processing...' : 'Accept'),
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
        ),
      ),
    );
  }
  
}