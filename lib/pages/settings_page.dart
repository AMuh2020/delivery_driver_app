import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:delivery_driver_app/controllers/settings_controller.dart';
import 'package:delivery_driver_app/utils/app_theme.dart';
import 'package:go_router/go_router.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SettingsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildProfileSection(context, controller),
            const SizedBox(height: 32),
            _buildSettingsItem(context, Icons.person_outline_rounded, 'Personal Details', () => context.push('/auth/personal-details')),
            _buildSettingsItem(context, Icons.verified_user_outlined, 'KYC Verification', () => context.push('/auth/kyc')),
            _buildSettingsItem(context, Icons.notifications_none_rounded, 'Notifications', () {}),
            _buildSettingsItem(context, Icons.help_outline_rounded, 'Help & Support', () {}),
            const SizedBox(height: 32),
            _buildLogoutButton(context, controller),
            const SizedBox(height: 24),
            const Text(
              'App Version 0.1.0',
              style: TextStyle(color: AppColors.textMedLight, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSection(BuildContext context, SettingsController controller) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: AppColors.primary.withOpacity(0.1),
              child: const Icon(Icons.person_rounded, size: 50, color: AppColors.primary),
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 16, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          controller.userProfile?.fullName ?? 'Driver Name',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        Text(
          controller.userProfile?.email ?? 'driver@example.com',
          style: const TextStyle(color: AppColors.textMedLight),
        ),
      ],
    );
  }

  Widget _buildSettingsItem(BuildContext context, IconData icon, String title, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: AppTheme.premiumCardDecoration(context),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, SettingsController controller) {
    return OutlinedButton.icon(
      onPressed: () => controller.logout(),
      icon: const Icon(Icons.logout_rounded),
      label: const Text('Logout'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.accent),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}