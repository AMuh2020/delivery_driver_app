import 'dart:convert';
import 'package:delivery_driver_app/globals.dart' as globals;
import 'package:delivery_driver_app/models/order.dart';
import 'package:delivery_driver_app/services/shared_preferences_service.dart';
import 'package:http/http.dart' as http;

class OrderApiService {
  // Use a private static instance to follow the Singleton pattern
  static final OrderApiService _instance = OrderApiService._internal();

  // A private constructor to prevent direct instantiation
  OrderApiService._internal();

  // A factory constructor to return the singleton instance
  factory OrderApiService() {
    return _instance;
  }

  final String _baseUrl = globals.serverUrl;
  final SharedPreferencesService _prefs = SharedPreferencesService();

  // Get authentication headers
  Map<String, String> _getAuthHeaders() {
    final token = _prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json; charset=UTF-8',
      if (token != null) 'Authorization': 'Token $token',
    };
  }

  // Accept an order
  // Future<Map<String, dynamic>> acceptOrder(String orderId) async {
  //   try {
  //     final response = await http.post(
  //       Uri.parse('$_baseUrl/api/orders/$orderId/accept/'),
  //       headers: _getAuthHeaders(),
  //       body: jsonEncode({
  //         'driver_id': _prefs.getInt('driver_id'),
  //         'accepted_at': DateTime.now().toIso8601String(),
  //       }),
  //     );
  //     print('Accepting order response: ${response.body}');
  //     final responseData = jsonDecode(response.body);
      
  //     print('Response data: $responseData');
  //     if (response.statusCode == 200) {
  //       // Store the accepted order ID for location tracking
  //       await _prefs.setInt('current_order_id', int.parse(orderId));
  //       return {
  //         'success': true,
  //         'message': 'Order accepted successfully',
  //         'data': responseData,
  //       };
  //     } else {
  //       return {
  //         'success': false,
  //         'message': responseData['message'] ?? 'Failed to accept order',
  //         'error': responseData,
  //       };
  //     }
  //   } catch (e) {
  //     print('Error accepting order: $e');
  //     return {
  //       'success': false,
  //       'message': 'Network error occurred',
  //       'error': e.toString(),
  //     };
  //   }
  // }

  // Decline an order
  // Future<Map<String, dynamic>> declineOrder(String orderId, {String? reason}) async {
  //   try {
  //     final response = await http.post(
  //       Uri.parse('$_baseUrl/api/orders/$orderId/decline/'),
  //       headers: _getAuthHeaders(),
  //       body: jsonEncode({
  //         'driver_id': _prefs.getInt('driver_id'),
  //         'declined_at': DateTime.now().toIso8601String(),
  //         'reason': reason ?? 'Driver declined',
  //       }),
  //     );

  //     final responseData = jsonDecode(response.body);
      
  //     if (response.statusCode == 200) {
  //       return {
  //         'success': true,
  //         'message': 'Order declined successfully',
  //         'data': responseData,
  //       };
  //     } else {
  //       return {
  //         'success': false,
  //         'message': responseData['message'] ?? 'Failed to decline order',
  //         'error': responseData,
  //       };
  //     }
  //   } catch (e) {
  //     print('Error declining order: $e');
  //     return {
  //       'success': false,
  //       'message': 'Network error occurred',
  //       'error': e.toString(),
  //     };
  //   }
  // }

  // Get order details
  // Future<Map<String, dynamic>> getOrderDetails(String orderId) async {
  //   try {
  //     final response = await http.get(
  //       Uri.parse('$_baseUrl/api/orders/$orderId/'),
  //       headers: _getAuthHeaders(),
  //     );

  //     final responseData = jsonDecode(response.body);
      
  //     if (response.statusCode == 200) {
  //       return {
  //         'success': true,
  //         'data': responseData,
  //       };
  //     } else {
  //       return {
  //         'success': false,
  //         'message': responseData['message'] ?? 'Failed to get order details',
  //         'error': responseData,
  //       };
  //     }
  //   } catch (e) {
  //     print('Error getting order details: $e');
  //     return {
  //       'success': false,
  //       'message': 'Network error occurred',
  //       'error': e.toString(),
  //     };
  //   }
  // }

  // Update order status (picked up, delivered, etc.)
  // Future<Map<String, dynamic>> updateOrderStatus(String orderId, String status) async {
  //   try {
  //     final response = await http.patch(
  //       Uri.parse('$_baseUrl/api/orders/$orderId/status/'),
  //       headers: _getAuthHeaders(),
  //       body: jsonEncode({
  //         'status': status,
  //         'driver_id': _prefs.getInt('driver_id'),
  //         'updated_at': DateTime.now().toIso8601String(),
  //       }),
  //     );

  //     final responseData = jsonDecode(response.body);
      
  //     if (response.statusCode == 200) {
  //       return {
  //         'success': true,
  //         'message': 'Order status updated successfully',
  //         'data': responseData,
  //       };
  //     } else {
  //       return {
  //         'success': false,
  //         'message': responseData['message'] ?? 'Failed to update order status',
  //         'error': responseData,
  //       };
  //     }
  //   } catch (e) {
  //     print('Error updating order status: $e');
  //     return {
  //       'success': false,
  //       'message': 'Network error occurred',
  //       'error': e.toString(),
  //     };
  //   }
  // }

  // Get driver's order history
  Future<List<HistoryOrder>> getOrderHistory({int page = 1, int limit = 20}) async {
    try {
      final driverId = _prefs.getInt('driver_id');
      final response = await http.get(
        Uri.parse('$_baseUrl/api/orders/'), // driver/$driverId/history/?page=$page&limit=$limit
        headers: _getAuthHeaders(),
      );
      print('Response status code: ${response.statusCode}');
      print('Getting order history response: ${response.body}');
      final responseData = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        return (responseData as List)
            .map((order) => HistoryOrder.fromJson(order))
            .toList();
      } else {
        print('Failed to get order history: ${responseData['message']}');
        return [];
      }
    } catch (e) {
      print('Error getting order history: $e');
      return [];
    }
  }

  // Complete delivery TODO: get rid of this method, use websocket instead
  // Future<Map<String, dynamic>> completeDelivery(String orderId) async {
  //   try {
  //     final response = await http.post(
  //       Uri.parse('$_baseUrl/api/orders/$orderId/complete/'),
  //       headers: _getAuthHeaders(),
  //       body: jsonEncode({
  //         'driver_id': _prefs.getInt('driver_id'),
  //         'completed_at': DateTime.now().toIso8601String(),
  //       }),
  //     );

  //     final responseData = jsonDecode(response.body);
      
  //     if (response.statusCode == 200) {
  //       // Clear the current order ID
  //       await _prefs.remove('current_order_id');
  //       return {
  //         'success': true,
  //         'message': 'Delivery completed successfully',
  //         'data': responseData,
  //       };
  //     } else {
  //       return {
  //         'success': false,
  //         'message': responseData['message'] ?? 'Failed to complete delivery',
  //         'error': responseData,
  //       };
  //     }
  //   } catch (e) {
  //     print('Error completing delivery: $e');
  //     return {
  //       'success': false,
  //       'message': 'Network error occurred',
  //       'error': e.toString(),
  //     };
  //   }
  // }
}
