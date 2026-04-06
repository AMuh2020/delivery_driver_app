import 'package:flutter/material.dart';
import 'package:delivery_driver_app/components/order_request_map_view.dart';
import 'dart:async';
import 'package:delivery_driver_app/models/order_assignment_request.dart';

class OrderRequestDialog extends StatefulWidget {
  final OrderAssignmentRequest orderRequest;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onTimeout;
  final bool isProcessing;

  const OrderRequestDialog({
    super.key,
    required this.orderRequest,
    required this.onAccept,
    required this.onReject,
    required this.onTimeout,
    required this.isProcessing,
  });

  @override
  State<OrderRequestDialog> createState() => _OrderRequestDialogState();
}

class _OrderRequestDialogState extends State<OrderRequestDialog> {
  Timer? _timer;
  int _timeRemaining = 15;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      setState(() {
        _timeRemaining--;
      });

      if (_timeRemaining <= 0) {
        widget.onTimeout();
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(
          maxWidth: 400,
          maxHeight: 700,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with timer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Column(
                children: [
                  // Timer countdown
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _timeRemaining <= 5 ? Colors.red : Colors.orange,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Text(
                      '$_timeRemaining',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'New Order Available!',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            
            // Content area
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Map section
                    OrderRequestMapView(orderRequest: widget.orderRequest),
                    const SizedBox(height: 16),
                    
                    // Order details
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        children: [
                          _buildOrderDetailRow('Delivery Fee', '\$${widget.orderRequest.payout}'),
                          _buildOrderDetailRow('Restaurant', widget.orderRequest.restaurantName),
                          _buildOrderDetailRow('Pickup Location', widget.orderRequest.restaurantAddress.fullAddress),
                          _buildOrderDetailRow('Delivery Location', widget.orderRequest.customerAddress.fullAddress),
                          _buildOrderDetailRow('Restaurant Phone', widget.orderRequest.restaurantPhone),
                          _buildOrderDetailRow('Pickup Time Est.', widget.orderRequest.pickupTimeEstimate),
                          _buildOrderDetailRow('Delivery Time Est.', widget.orderRequest.deliveryTimeEstimate),
                          _buildOrderDetailRow('Distance', widget.orderRequest.distance),
                          _buildOrderDetailRow('Items', '${widget.orderRequest.numberOfItems}'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Action buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: widget.isProcessing ? null : widget.onReject,
                      icon: widget.isProcessing 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.close),
                      label: Text(widget.isProcessing ? 'Processing...' : 'Decline'),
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
                      onPressed: widget.isProcessing ? null : widget.onAccept,
                      icon: widget.isProcessing 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.check),
                      label: Text(widget.isProcessing ? 'Processing...' : 'Accept'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
            width: 100,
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
