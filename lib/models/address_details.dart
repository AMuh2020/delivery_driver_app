import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Address details data structure
class AddressDetails {
  final String street;
  final String city;
  final String state;
  final String postalCode;
  final LatLng location;

  AddressDetails({
    required this.street,
    required this.city,
    required this.state,
    required this.postalCode,
    required this.location,
  });

  factory AddressDetails.fromJson(Map<String, dynamic> json) {
    return AddressDetails(
      street: json['street'] ?? json['street_address'] ?? '',
      city: json['city'] ?? '',
      state: json['state'] ?? '',
      postalCode: json['zip'] ?? '',
      location: LatLng(
        (json['latitude'] ?? 0.0).toDouble(),
        (json['longitude'] ?? 0.0).toDouble(),
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'street': street,
      'city': city,
      'state': state,
      'zip': postalCode,
      'longitude': location.longitude,
      'latitude': location.latitude,
    };
  }

  String get fullAddress => '$street, $city, $state $postalCode';
}