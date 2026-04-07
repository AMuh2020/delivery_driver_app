import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:delivery_driver_app/controllers/home_controller.dart';
import 'package:delivery_driver_app/services/ws/ws_types.dart';
import 'package:delivery_driver_app/utils/app_theme.dart';
import 'package:delivery_driver_app/components/order_request_overlay.dart';
import 'package:delivery_driver_app/models/current_assignment.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Show overlay if there's a new order request
    if (controller.currentOrderRequest != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showOrderRequestOverlay(context, controller);
      });
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildAppBar(context, controller),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusCard(context, controller),
                  const SizedBox(height: 16),
                  if (controller.currentAssignment != null) 
                    _buildActiveAssignmentCard(context, controller)
                  else if (controller.isAvailable)
                    _buildSearchingForOrdersAnimation(context)
                  else
                    _buildQuickTipsCard(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, HomeController controller) {
    final isOnline = controller.isOnline;
    return SliverAppBar(
      floating: true,
      expandedHeight: 120,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back,',
                        style: TextStyle(fontSize: 14, color: AppColors.textMedLight),
                      ),
                      Text(
                        'Driver John', // Should come from controller
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  _buildOnlineToggle(context, controller),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOnlineToggle(BuildContext context, HomeController controller) {
    final isOnline = controller.isOnline;
    return GestureDetector(
      onTap: () => controller.toggleAvailability(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          gradient: isOnline ? AppColors.primaryGradient : null,
          color: isOnline ? null : Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(30),
          boxShadow: isOnline ? [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ] : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.webSocketState == WebSocketState.connecting || controller.webSocketState == WebSocketState.reconnecting)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            else
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: isOnline ? Colors.white : Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
            const SizedBox(width: 8),
            Text(
              isOnline ? 'ONLINE' : 'OFFLINE',
              style: TextStyle(
                color: isOnline ? Colors.white : Colors.grey,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context, HomeController controller) {
    IconData icon;
    String title;
    String subtitle;
    Color color;

    if (controller.isOnline) {
      if (controller.isOnAssignment) {
        icon = Icons.local_shipping_rounded;
        title = 'On Assignment';
        subtitle = 'You have 1 active delivery';
        color = AppColors.info;
      } else if (controller.isAvailable) {
        icon = Icons.radio_button_checked_rounded;
        title = 'Waiting for orders';
        subtitle = 'Searching for deliveries in your area...';
        color = AppColors.success;
      } else {
        icon = Icons.info_outline;
        title = 'Connecting...';
        subtitle = 'Setting up websocket...';
        color = AppColors.warning;
      }
    } else {
      icon = Icons.power_settings_new_rounded;
      title = 'You are Offline';
      subtitle = 'Go online to start receiving orders';
      color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.premiumCardDecoration(context),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.textMedLight, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveAssignmentCard(BuildContext context, HomeController controller) {
    final assignment = controller.currentAssignment!;
    final business = assignment.businessDetails;
    
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ACTIVE DELIVERY',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  assignment.phase.name.toUpperCase().replaceAll('_', ' '),
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            "${business.name}",
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "${business.address.street}",
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              _buildAssignmentAction(Icons.phone_rounded, 'Call Store', () {}),
              const SizedBox(width: 16),
              _buildAssignmentAction(Icons.navigation_rounded, 'Navigate', () {}),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => _handleAssignmentAction(context, controller),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(56),
            ),
            child: Text(_getActionText(assignment.phase)),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchingForOrdersAnimation(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 40),
      child: Center(
        child: Column(
          children: [
            const CircularProgressIndicator(strokeWidth: 2),
            const SizedBox(height: 16),
            const Text(
              'Finding high priority orders nearby...',
              style: TextStyle(color: AppColors.textMedLight),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickTipsCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.secondary.withOpacity(0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.secondary.withOpacity(0.1)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pro Tip',
            style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Make sure your battery is charged and your GPS is set to high accuracy for best results.',
            style: TextStyle(color: AppColors.textMedLight, fontSize: 14),
          ),
        ],
      ),
    );
  }

  String _getActionText(AssignmentPhase phase) {
    switch (phase) {
      case AssignmentPhase.assigned:
      case AssignmentPhase.enRoutePickup:
        return 'Arrived at Pickup';
      case AssignmentPhase.readyForPickup:
        return 'Confirm Pickup';
      case AssignmentPhase.enRouteDelivery:
        return 'Complete Delivery';
      default:
        return 'Update Status';
    }
  }

  void _handleAssignmentAction(BuildContext context, HomeController controller) {
    final phase = controller.currentAssignment!.phase;
    if (phase == AssignmentPhase.enRouteDelivery) {
       _showCompletionDialog(context, controller);
    } else if (phase == AssignmentPhase.readyForPickup) {
      controller.confirmPickup();
    }
  }

  void _showCompletionDialog(BuildContext context, HomeController controller) {
     final codeController = TextEditingController();
     showDialog(
       context: context,
       builder: (context) => AlertDialog(
         title: const Text('Enter Delivery Code'),
         content: TextField(
           controller: codeController,
           decoration: const InputDecoration(hintText: '4-digit code'),
           keyboardType: TextInputType.number,
         ),
         actions: [
           TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
           TextButton(onPressed: () {
             controller.completeDelivery(codeController.text);
             Navigator.pop(context);
           }, child: const Text('Submit')),
         ],
       )
     );
  }

  void _showOrderRequestOverlay(BuildContext context, HomeController controller) {
    final request = controller.currentOrderRequest;
    if (request == null) return;
    
    // Clear the active controller request so we don't show it again immediately
    // but the overlay widget keeps its own local copy from parameter.
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: false,
      isDismissible: false,
      builder: (context) => OrderRequestOverlay(
        request: request,
        onAccept: () {
          controller.acceptOrder();
          Navigator.pop(context);
        },
        onReject: () {
          controller.rejectOrder();
          Navigator.pop(context);
        },
        onTimeout: () {
          controller.rejectOrder(reason: 'Timeout');
          Navigator.pop(context);
        },
      ),
    ).then((_) => controller.clearRequest());
  }
}
