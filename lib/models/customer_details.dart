import 'package:delivery_driver_app/models/address_details.dart';

/// Customer details data structure
class CustomerDetails {
  final String name;
  final String phone;
  final AddressDetails address;

  CustomerDetails({
    required this.name,
    required this.phone,
    required this.address,
  });

  factory CustomerDetails.fromJson(Map<String, dynamic> json) {
    return CustomerDetails(
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      address: AddressDetails.fromJson(json['address'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'phone': phone,
      'address': address.toJson(),
    };
  }
}