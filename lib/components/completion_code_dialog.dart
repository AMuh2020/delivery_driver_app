import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:delivery_driver_app/utils/general_utils.dart' as general_utils;

class CompletionCodeDialog extends StatefulWidget {
  final Function(String) onSuccess;
  final VoidCallback onCancel;
  
  const CompletionCodeDialog({
    super.key,
    required this.onSuccess,
    required this.onCancel,
  });

  @override
  State<CompletionCodeDialog> createState() => _CompletionCodeDialogState();
}

class _CompletionCodeDialogState extends State<CompletionCodeDialog> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _validateCode() async {
    final code = _codeController.text.trim();
    
    if (code.length != 4) {
      _showErrorMessage('Please enter a 4-digit code');
      return;
    }

    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      _showErrorMessage('Code must contain only numbers');
      return;
    }
    Navigator.of(context).pop();
    widget.onSuccess(code);
  }

  void _showErrorMessage(String message) {
    general_utils.showSnackbar(
      context,
      message,
      general_utils.SnackBarType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Enter Completion Code',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Please enter the 4-digit completion code provided by the customer:',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 8,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: InputDecoration(
              counterText: '',
              hintText: '----',
              hintStyle: TextStyle(
                fontSize: 24,
                color: Colors.grey[400],
                letterSpacing: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.blue),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.blue, width: 2),
              ),
            ),
            onChanged: (value) {
              if (value.length == 4) {
                // Auto-validate when 4 digits are entered
                _validateCode();
              }
            },
            autofocus: true,
          ),
          const SizedBox(height: 16),
          const Text(
            'The customer should provide this code to confirm delivery completion.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: widget.onCancel,
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _validateCode,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
          child: const Text('Complete'),
        ),
      ],
    );
  }
}
