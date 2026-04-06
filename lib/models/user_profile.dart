enum UserType { customer, driver, businessStaff, admin }

class UserProfile {
  final String id; // UUID
  final UserType userType;
  final String firstName;
  final String lastName;
  final String email;
  final String phoneNumber;
  final String profilePictureUrl;

  UserProfile({
    required this.id,
    required this.userType,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phoneNumber,
    required this.profilePictureUrl,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'],
      userType: _parseUserType(json['user_type']),
      firstName: json['first_name'] ?? '',
      lastName: json['last_name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'] ?? '',
      profilePictureUrl: json['profile_picture_url'] ?? '',
    );
  }

  static UserType _parseUserType(String? type) {
    switch (type?.toUpperCase()) {
      case 'CUSTOMER': return UserType.customer;
      case 'DRIVER': return UserType.driver;
      case 'BUSINESS_STAFF': return UserType.businessStaff;
      case 'ADMIN': return UserType.admin;
      default: return UserType.customer;
    }
  }
}