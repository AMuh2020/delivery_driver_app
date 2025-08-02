import 'package:flutter/material.dart';

// Common order models shared across the app
class Order {
  final String id;
  final String restaurantName;
  final String customerName;
  final String pickupAddress;
  final String deliveryAddress;
  // final double orderValue;
  final double deliveryFee;
  final DateTime orderTime;
  final String? specialInstructions;

  Order({
    required this.id,
    required this.restaurantName,
    required this.customerName,
    required this.pickupAddress,
    required this.deliveryAddress,
    // required this.orderValue,
    required this.deliveryFee,
    required this.orderTime,
    this.specialInstructions,
  });

  factory Order.fromJson(Map<String, dynamic> map) {
    return Order(
      id: map['order_id'].toString(),
      restaurantName: map['restaurant_name'] ?? 'Unknown Restaurant',
      customerName: map['customer_name'] ?? 'Unknown Customer',
      pickupAddress: map['pickup_address'] ?? '',
      deliveryAddress: map['delivery_address'] ?? '',
      // orderValue: double.tryParse(map['order_value'].toString()) ?? 0.0,
      deliveryFee: double.tryParse(map['delivery_fee'].toString()) ?? 0.0,
      orderTime: map['order_time'] != null ? DateTime.parse(map['order_time']) : DateTime.now(),
      specialInstructions: map['special_instructions'],
    );
  }
}

// Enhanced Order model for history with additional fields
class HistoryOrder extends Order {
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final String status;
  final double? earnings;
  final double? tip;
  final int? rating;
  final String? customerFeedback;

  HistoryOrder({
    required super.id,
    required super.restaurantName,
    required super.customerName,
    required super.pickupAddress,
    super.deliveryAddress = '', // Driver does not need this
    // required super.orderValue,
    required super.deliveryFee,
    required super.orderTime,
    super.specialInstructions,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    required this.status,
    this.earnings,
    this.tip,
    this.rating,
    this.customerFeedback,
  });

  factory HistoryOrder.fromJson(Map<String, dynamic> map) {
    return HistoryOrder(
      id: map['id'].toString(),
      restaurantName: map['restaurant_name'] ?? 'Unknown Restaurant',
      customerName: map['customer_name'] ?? 'Unknown Customer',
      pickupAddress: map['pickup_address'] ?? '',
      // deliveryAddress: map['delivery_address'] ?? '',
      // orderValue: double.tryParse(map['order_value'].toString()) ?? 0.0,
      deliveryFee: double.tryParse(map['delivery_fee'].toString()) ?? 0.0,
      orderTime: map['order_time'] != null ? DateTime.parse(map['order_time']) : DateTime.now(),
      specialInstructions: map['special_instructions'],
      acceptedAt: map['accepted_at'] != null ? DateTime.parse(map['accepted_at']) : null,
      pickedUpAt: map['picked_up_at'] != null ? DateTime.parse(map['picked_up_at']) : null,
      deliveredAt: map['delivered_at'] != null ? DateTime.parse(map['delivered_at']) : null,
      status: map['status'] ?? 'unknown',
      earnings: double.tryParse(map['earnings'].toString()),
      tip: double.tryParse(map['tip'].toString()),
      rating: int.tryParse(map['rating'].toString()),
      customerFeedback: map['customer_feedback'],
    );
  }

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'in_progress':
        return Colors.blue;
      case 'picked_up':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String get statusDisplayText {
    switch (status) {
      case 'DELIVERED':
        return 'Delivered';
      case 'CANCELLED':
        return 'Cancelled';
      case 'ON_THE_WAY':
        return 'On The Way';
      case 'PICKED_UP':
        return 'Picked Up';
      case 'CANCELLED_BY_CUSTOMER':
        return 'Cancelled by Customer';
      case 'CANCELLED_BY_RESTAURANT':   
        return 'Cancelled by Restaurant';
      case 'CANCELLED_BY_SYSTEM':
        return 'Cancelled by System';
      default:
        return 'Unknown';
    }
  }

  double get totalEarnings => (earnings ?? 0.0) + (tip ?? 0.0);
}