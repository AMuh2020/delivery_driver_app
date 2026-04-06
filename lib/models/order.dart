import 'package:flutter/material.dart';

// Common order models shared across the app
class Order {
  final int id;
  final String? customerId; // UUID
  final String? driverId; // UUID
  final String businessName; // Changed from restaurantName
  final String customerName;
  final String pickupAddress;
  final String deliveryAddress;
  final double deliveryFee;
  final DateTime orderTime;
  final String? specialInstructions;
  final String status;

  Order({
    required this.id,
    this.customerId,
    this.driverId,
    required this.businessName,
    required this.customerName,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.deliveryFee,
    required this.orderTime,
    this.specialInstructions,
    required this.status,
  });

  factory Order.fromJson(Map<String, dynamic> map) {
    return Order(
      id: map['id'] ?? map['order_id'] ?? 0,
      customerId: map['customer_id'],
      driverId: map['driver_id'],
      businessName: map['business_name'] ?? map['restaurant_name'] ?? 'Unknown Business',
      customerName: map['customer_name'] ?? 'Unknown Customer',
      pickupAddress: map['pickup_address'] ?? '',
      deliveryAddress: map['delivery_address'] ?? '',
      deliveryFee: double.tryParse(map['delivery_fee'].toString()) ?? 0.0,
      orderTime: map['order_time'] != null ? DateTime.parse(map['order_time']) : DateTime.now(),
      specialInstructions: map['special_instructions'],
      status: map['status'] ?? 'PENDING',
    );
  }
}

// Enhanced Order model for history with additional fields
class HistoryOrder extends Order {
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final double? earnings;
  final double? tip;
  final int? rating;
  final String? customerFeedback;
  final String? businessType; // RESTAURANT, RETAIL, PHARMACY

  HistoryOrder({
    required super.id,
    required super.businessName,
    required super.customerName,
    required super.pickupAddress,
    super.deliveryAddress = '',
    required super.deliveryFee,
    required super.orderTime,
    super.specialInstructions,
    required super.status,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.earnings,
    this.tip,
    this.rating,
    this.customerFeedback,
    this.businessType,
  });

  factory HistoryOrder.fromJson(Map<String, dynamic> map) {
    return HistoryOrder(
      id: map['id'] ?? map['order_id'] ?? 0,
      businessName: map['business_name'] ?? map['restaurant_name'] ?? 'Unknown Business',
      customerName: map['customer_name'] ?? 'Unknown Customer',
      pickupAddress: map['pickup_address'] ?? '',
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
      businessType: map['business_type'],
    );
  }

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'on_the_way':
      case 'picked_up':
        return Colors.orange;
      case 'assigned':
      case 'preparing':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String get statusDisplayText {
    switch (status.toUpperCase()) {
      case 'DELIVERED':
        return 'Delivered';
      case 'CANCELLED':
        return 'Cancelled';
      case 'ON_THE_WAY':
        return 'On The Way';
      case 'PICKED_UP':
        return 'Picked Up';
      case 'ASSIGNED':
        return 'Assigned';
      default:
        return status;
    }
  }

  double get totalEarnings => (earnings ?? 0.0) + (tip ?? 0.0);
}