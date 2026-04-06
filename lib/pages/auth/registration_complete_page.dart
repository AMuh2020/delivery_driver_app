import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/utils/app_theme.dart';

class RegistrationCompletePage extends StatelessWidget {
  const RegistrationCompletePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded, size: 100, color: AppColors.success),
              ),
              const SizedBox(height: 48),
              const Text('Application Submitted!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              const Text('Our team is reviewing your details. We\'ll notify you via SMS once your account is active.', 
                style: TextStyle(fontSize: 16, color: AppColors.textMedLight), textAlign: TextAlign.center),
              const SizedBox(height: 48),
              
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.info.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.info.withOpacity(0.1)),
                ),
                child: const Column(
                  children: [
                    _InfoRow(icon: Icons.timer_outlined, text: 'Review takes 1-2 business days'),
                    SizedBox(height: 16),
                    _InfoRow(icon: Icons.sms_outlined, text: 'Wait for the SMS confirmation'),
                    SizedBox(height: 16),
                    _InfoRow(icon: Icons.map_outlined, text: 'Get ready to start delivering!'),
                  ],
                ),
              ),
              
              const Spacer(),
              FilledButton(
                onPressed: () => context.go('/auth/login'),
                child: const Text('Return to Sign In'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.info),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500))),
      ],
    );
  }
}
