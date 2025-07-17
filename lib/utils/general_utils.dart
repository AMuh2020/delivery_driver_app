import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:flutter/material.dart';

enum SnackBarType {
  success,
  error,
  info,
  warning,
}
// snackbar utility function
void showSnackbar(BuildContext context, String message, SnackBarType type,{Duration duration = const Duration(seconds: 3)}) {
  Color backgroundColor;
  IconData icon;

  switch (type) {
    case SnackBarType.success:
      backgroundColor = Colors.green;
      icon = Icons.check_circle;
      break;
    case SnackBarType.error:
      backgroundColor = Colors.red;
      icon = Icons.error;
      break;
    case SnackBarType.info:
      backgroundColor = Colors.blue;
      icon = Icons.info;
      break;
    case SnackBarType.warning:
      backgroundColor = Colors.orange;
      icon = Icons.warning;
      break;

  }

  final snackBar = SnackBar(
    content: Row(
      children: [
        Icon(icon, color: Colors.white),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              // fontSize: 16.0,
              // fontWeight: FontWeight.w500
            ),
          )
        ),
      ],
    ),
    backgroundColor: backgroundColor,
    behavior: SnackBarBehavior.floating,
    duration: duration,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8.0),
    ),
  );

  ScaffoldMessenger.of(context).showSnackBar(snackBar);
}


// void saveOrder(Map<String, dynamic> OrderDetails){
//   final _prefs = SharedPreferencesService();
  
//   // save accepted order for persistance over the course of the delivery
//   _prefs.setString(key, value);
  
// }