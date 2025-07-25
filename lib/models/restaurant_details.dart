import 'package:delivery_driver_app/models/address_details.dart';
/// Restaurant details data structure
class RestaurantDetails {
  final String name;
  final String phone;
  final AddressDetails address;

  RestaurantDetails({
    required this.name,
    required this.phone,
    required this.address,
  });

  factory RestaurantDetails.fromJson(Map<String, dynamic> json) {
    return RestaurantDetails(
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