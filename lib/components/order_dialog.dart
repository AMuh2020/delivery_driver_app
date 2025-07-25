import 'package:flutter/material.dart';
import 'dart:async';
import 'package:delivery_driver_app/models/order.dart';

class OrderDialog extends StatefulWidget {
  final Order order;
  final int time;
  final bool isProcessingOrder;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onTimeout;
  
  const OrderDialog({
    super.key,
    required this.order,
    required this.time,
    required this.isProcessingOrder,
    required this.onAccept,
    required this.onDecline,
    required this.onTimeout,
  });

  @override
  State<OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends State<OrderDialog> {
  Timer? _timer;
  int timeRemaining = 0;
  

  @override
  void initState() {
    super.initState();
    timeRemaining = widget.time;
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          timeRemaining--;
        });

        if (timeRemaining <= 0) {
          _timer?.cancel();
          // Auto-timeout when timer reaches 0
          widget.onTimeout();
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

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
            _buildOrderDetailRow('Restaurant', widget.order.restaurantName),
            _buildOrderDetailRow('Customer', widget.order.customerName),
            _buildOrderDetailRow('Pickup', widget.order.pickupAddress),
            _buildOrderDetailRow('Delivery', widget.order.deliveryAddress),
            _buildOrderDetailRow('Delivery Fee', '\$${widget.order.deliveryFee.toStringAsFixed(2)}'),
            
            if (widget.order.specialInstructions != null)
              _buildOrderDetailRow('Instructions', widget.order.specialInstructions!),
          ],
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: widget.isProcessingOrder ? null : widget.onDecline,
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
                onPressed: widget.isProcessingOrder ? null : widget.onAccept,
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
