import 'package:flutter/material.dart';

class WaitingForOrder extends StatefulWidget {
  const WaitingForOrder({super.key});

  @override
  State<WaitingForOrder> createState() => _WaitingForOrderState();
}

class _WaitingForOrderState extends State<WaitingForOrder> {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.hourglass_empty, color: Colors.green, size: 48),
          const SizedBox(height: 16),
          Text(
            'Waiting for orders...',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.green,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You\'re online and ready to receive delivery orders. Orders will appear here when available.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}