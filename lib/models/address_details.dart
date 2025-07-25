/// Address details data structure
class AddressDetails {
  final String street;
  final String city;
  final String state;
  final String zip;
  final double longitude;
  final double latitude;

  AddressDetails({
    required this.street,
    required this.city,
    required this.state,
    required this.zip,
    required this.longitude,
    required this.latitude,
  });

  factory AddressDetails.fromJson(Map<String, dynamic> json) {
    return AddressDetails(
      street: json['street'] ?? '',
      city: json['city'] ?? '',
      state: json['state'] ?? '',
      zip: json['zip'] ?? '',
      longitude: (json['longitude'] ?? 0.0).toDouble(),
      latitude: (json['latitude'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'street': street,
      'city': city,
      'state': state,
      'zip': zip,
      'longitude': longitude,
      'latitude': latitude,
    };
  }

  String get fullAddress => '$street, $city, $state $zip';
}