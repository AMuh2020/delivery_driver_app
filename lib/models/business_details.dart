import 'package:delivery_driver_app/models/address_details.dart';

enum BusinessType {
  restaurant,
  retail,
  pharmacy,
  grocery;

  static BusinessType fromString(String? value) {
    switch (value?.toUpperCase()) {
      case 'RETAIL':
        return BusinessType.retail;
      case 'PHARMACY':
        return BusinessType.pharmacy;
      case 'GROCERY':
        return BusinessType.grocery;
      case 'RESTAURANT':
      default:
        return BusinessType.restaurant;
    }
  }

  String toJson() => name.toUpperCase();
}

/// Generic business details data structure supporting multi-vertical pivot
class BusinessDetails {
  final String name;
  final String phone;
  final AddressDetails address;
  final BusinessType type;
  final String? logoUrl;

  BusinessDetails({
    required this.name,
    required this.phone,
    required this.address,
    this.type = BusinessType.restaurant,
    this.logoUrl,
  });

  factory BusinessDetails.fromJson(Map<String, dynamic> json) {
    return BusinessDetails(
      name: json['name'] ?? json['restaurantName'] ?? '',
      phone: json['phone'] ?? json['restaurantPhone'] ?? '',
      address: AddressDetails.fromJson(json['address'] ?? json['businessAddress'] ?? json['restaurantAddress'] ?? {}),
      type: BusinessType.fromString(json['business_type'] ?? json['type']),
      logoUrl: json['logo_url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'phone': phone,
      'address': address.toJson(),
      'business_type': type.toJson(),
      'logo_url': logoUrl,
    };
  }
}
