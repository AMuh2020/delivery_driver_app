import 'package:flutter/material.dart';
import 'package:delivery_driver_app/pages/map_test_page.dart';

class DebugSection extends StatelessWidget {
  final VoidCallback onSimulateOrder;
  
  const DebugSection({
    super.key,
    required this.onSimulateOrder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Test Controls',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: onSimulateOrder,
                icon: const Icon(Icons.notifications),
                label: const Text('Test Order'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MapTestPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.map),
                label: const Text('Test Map'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
