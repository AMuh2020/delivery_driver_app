import 'package:delivery_driver_app/models/address_details.dart';
import 'package:delivery_driver_app/models/business_details.dart';

/// Order assignment request data structure for incoming order requests
class OrderAssignmentRequest {
  final String orderId;
  final AddressDetails customerAddress;
  final BusinessDetails business;
  final String payout;
  final String pickupTimeEstimate;
  final String deliveryTimeEstimate;
  final String distance;
  final int numberOfItems;

  OrderAssignmentRequest({
    required this.orderId,
    required this.customerAddress,
    required this.business,
    required this.payout,
    required this.pickupTimeEstimate,
    required this.deliveryTimeEstimate,
    required this.distance,
    required this.numberOfItems,
  });

  factory OrderAssignmentRequest.fromJson(Map<String, dynamic> json) {
    return OrderAssignmentRequest(
      orderId: json['orderId'] ?? '',
      customerAddress: AddressDetails.fromJson(json['customerAddress'] ?? {}),
      business: BusinessDetails.fromJson(json), // BusinessDetails.fromJson handles old and new naming
      payout: json['payout'].toString(),
      pickupTimeEstimate: json['pickupTimeEstimate'] ?? '',
      deliveryTimeEstimate: json['deliveryTimeEstimate'] ?? '',
      distance: json['distance'] ?? '0.00',
      numberOfItems: json['numberOfItems'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'customerAddress': customerAddress.toJson(),
      ...business.toJson(),
      'payout': payout,
      'pickupTimeEstimate': pickupTimeEstimate,
      'deliveryTimeEstimate': deliveryTimeEstimate,
      'distance': distance,
      'numberOfItems': numberOfItems,
    };
  }
}