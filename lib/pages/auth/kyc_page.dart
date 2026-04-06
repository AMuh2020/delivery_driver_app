import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_driver_app/services/driver_registration_service.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;
import 'package:delivery_driver_app/utils/app_theme.dart';

class KycPage extends StatefulWidget {
  const KycPage({super.key});

  @override
  State<KycPage> createState() => _KycPageState();
}

class _KycPageState extends State<KycPage> {
  final _registrationService = DriverRegistrationService();
  final _imagePicker = ImagePicker();
  
  String? _selectedDocumentType;
  File? _selectedImage;
  bool _isLoading = false;

  final List<Map<String, String>> _documentTypes = [
    {'value': 'drivers_license', 'display': 'Driver\'s License'},
    {'value': 'government_id', 'display': 'Government ID'},
    {'value': 'passport', 'display': 'Passport'},
  ];

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(source: source, imageQuality: 80);
      if (image != null) setState(() => _selectedImage = File(image.path));
    } catch (e) {
      if (mounted) general_utils.showSnackbar(context, 'Failed to pick image', general_utils.SnackBarType.error);
    }
  }

  Future<void> _submitKyc() async {
    if (_selectedDocumentType == null || _selectedImage == null) return;
    setState(() => _isLoading = true);

    try {
      final success = await _registrationService.registerStage3(
        documentType: _selectedDocumentType!,
        documentImage: _selectedImage!,
      );

      if (success && mounted) {
        context.pushReplacement('/auth/complete');
      }
    } catch (e) {
      if (mounted) general_utils.showSnackbar(context, 'Upload failed: $e', general_utils.SnackBarType.error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Identity')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.verified_user_outlined, size: 60, color: AppColors.primary),
              ),
              const SizedBox(height: 32),
              const Text('Identity Check', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const Text('Upload your identification document', style: TextStyle(color: AppColors.textMedLight)),
              const SizedBox(height: 48),
              
              _buildDropdown(),
              const SizedBox(height: 24),
              _buildImagePickerBox(),
              const SizedBox(height: 48),
              
              FilledButton(
                onPressed: _isLoading || _selectedImage == null || _selectedDocumentType == null ? null : _submitKyc,
                child: _isLoading 
                  ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Submit Application'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedDocumentType,
          isExpanded: true,
          hint: const Text('Select Document Type'),
          items: _documentTypes.map((doc) => DropdownMenuItem(value: doc['value'], child: Text(doc['display']!))).toList(),
          onChanged: (v) => setState(() => _selectedDocumentType = v),
        ),
      ),
    );
  }

  Widget _buildImagePickerBox() {
    return GestureDetector(
      onTap: () => _pickImage(ImageSource.camera),
      child: Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.primary.withOpacity(0.2), width: 2, style: BorderStyle.solid),
        ),
        child: _selectedImage == null 
          ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.camera_alt_outlined, size: 48, color: AppColors.primary),
                SizedBox(height: 12),
                Text('Tap to take photo', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
              ],
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.file(_selectedImage!, fit: BoxFit.cover),
            ),
      ),
    );
  }
}
