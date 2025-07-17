class RegistrationData {
  String? phoneNumber;
  String? password;
  String? fullName;
  DateTime? dateOfBirth;
  String? address;
  String? documentType;
  String? documentImagePath;
  String? uniqueRegistrationCode;
  String? lastStageCompleted;
  bool termsAccepted;

  RegistrationData({
    this.phoneNumber,
    this.password,
    this.fullName,
    this.dateOfBirth,
    this.address,
    this.documentType,
    this.documentImagePath,
    this.uniqueRegistrationCode,
    this.lastStageCompleted,
    this.termsAccepted = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'phone_number': phoneNumber,
      'password': password,
      'full_name': fullName,
      'date_of_birth': dateOfBirth?.toIso8601String(),
      'address': address,
      'document_type': documentType,
      'document_image_path': documentImagePath,
      'unique_registration_code': uniqueRegistrationCode,
      'last_stage_completed': lastStageCompleted,
      'terms_accepted': termsAccepted,
    };
  }

  factory RegistrationData.fromJson(Map<String, dynamic> json) {
    return RegistrationData(
      phoneNumber: json['phone_number'],
      password: json['password'],
      fullName: json['full_name'],
      dateOfBirth: json['date_of_birth'] != null 
          ? DateTime.parse(json['date_of_birth']) 
          : null,
      address: json['address'],
      documentType: json['document_type'],
      documentImagePath: json['document_image_path'],
      uniqueRegistrationCode: json['unique_registration_code'],
      lastStageCompleted: json['last_stage_completed'],
      termsAccepted: json['terms_accepted'] ?? false,
    );
  }

  RegistrationData copyWith({
    String? phoneNumber,
    String? password,
    String? fullName,
    DateTime? dateOfBirth,
    String? address,
    String? documentType,
    String? documentImagePath,
    String? uniqueRegistrationCode,
    String? lastStageCompleted,
    bool? termsAccepted,
  }) {
    return RegistrationData(
      phoneNumber: phoneNumber ?? this.phoneNumber,
      password: password ?? this.password,
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      documentType: documentType ?? this.documentType,
      documentImagePath: documentImagePath ?? this.documentImagePath,
      uniqueRegistrationCode: uniqueRegistrationCode ?? this.uniqueRegistrationCode,
      lastStageCompleted: lastStageCompleted ?? this.lastStageCompleted,
      termsAccepted: termsAccepted ?? this.termsAccepted,
    );
  }
}

enum RegistrationStatus {
  notFound,
  pendingOtpVerification,
  incomplete,
  registered,
  pending,
  active,
  rejected,
}

enum DocumentType {
  driversLicense('Driver\'s License'),
  governmentId('Government ID'),
  passport('Passport');

  const DocumentType(this.displayName);
  final String displayName;
}
