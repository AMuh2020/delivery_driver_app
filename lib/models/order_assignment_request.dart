import 'package:delivery_driver_app/models/customer_details.dart';
import 'package:delivery_driver_app/models/restaurant_details.dart';

/// Order assignment request data structure for incoming order requests
class OrderAssignmentRequest {
  final String orderId;
  final String deliveryFee;
  final String pickupTimeEstimate;
  final String deliveryTimeEstimate;
  final CustomerDetails customerDetails;
  final RestaurantDetails restaurantDetails;

  OrderAssignmentRequest({
    required this.orderId,
    required this.deliveryFee,
    required this.pickupTimeEstimate,
    required this.deliveryTimeEstimate,
    required this.customerDetails,
    required this.restaurantDetails,
  });

  factory OrderAssignmentRequest.fromJson(Map<String, dynamic> json) {
    print('OrderAssignmentRequest.fromJson: $json');
    return OrderAssignmentRequest(
      orderId: json['orderId'] ?? '',
      deliveryFee: json['deliveryFee'] ?? '0.00',
      pickupTimeEstimate: json['pickupTimeEstimate'] ?? '',
      deliveryTimeEstimate: json['deliveryTimeEstimate'] ?? '',
      customerDetails: CustomerDetails.fromJson(json['customerDetails'] ?? {}),
      restaurantDetails: RestaurantDetails.fromJson(json['restaurantDetails'] ?? {}),
    );
  }
}