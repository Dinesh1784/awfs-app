import '../../../core/theme/app_colors.dart';

enum Role {
  member('MEMBER', 'Member', 'MEM'),
  staff('STAFF', 'Staff', 'STF'),
  trainer('TRAINER', 'Trainer', 'TRA');

  const Role(this.api, this.label, this.prefix);
  final String api;
  final String label;
  final String prefix;

  Pastel get pastel => switch (this) {
    Role.member => Pastel.rose,
    Role.staff => Pastel.teal,
    Role.trainer => Pastel.violet,
  };

  static Role fromApi(String v) => values.firstWhere((e) => e.api == v);
}

enum NamePrefix {
  ms('MS', 'Ms'),
  mrs('MRS', 'Mrs'),
  miss('MISS', 'Miss'),
  mr('MR', 'Mr');

  const NamePrefix(this.api, this.label);
  final String api;
  final String label;
  static NamePrefix fromApi(String v) => values.firstWhere((e) => e.api == v);
}

enum Gender {
  female('FEMALE', 'Female'),
  male('MALE', 'Male'),
  other('OTHER', 'Other');

  const Gender(this.api, this.label);
  final String api;
  final String label;
  static Gender fromApi(String v) => values.firstWhere((e) => e.api == v);
}

enum UserStatus {
  active('ACTIVE', 'Active'),
  inactive('INACTIVE', 'Inactive');

  const UserStatus(this.api, this.label);
  final String api;
  final String label;
  static UserStatus fromApi(String v) => values.firstWhere((e) => e.api == v);
}

const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class User {
  User({
    required this.role,
    required this.personCode,
    required this.displayCode,
    required this.namePrefix,
    required this.name,
    required this.gender,
    required this.bloodGroup,
    required this.dateOfBirth,
    required this.age,
    required this.mobile,
    this.email,
    this.doorNo,
    required this.addressLine1,
    this.addressLine2,
    this.landmark,
    required this.city,
    required this.state,
    required this.pincode,
    required this.emergencyContactName,
    required this.emergencyContactMobile,
    required this.joiningDate,
    required this.status,
    this.occupation,
    this.organization,
    this.sourceOfDiscovery,
    this.referredByPersonCode,
    this.referredByName,
    this.specialization,
    required this.hasPhoto,
    this.currentPhotoId,
    required this.updatedAt,
  });

  final Role role;
  final String personCode;
  final String displayCode;
  final NamePrefix namePrefix;
  final String name;
  final Gender gender;
  final String bloodGroup;
  final DateTime dateOfBirth;
  final int? age;
  final String mobile;
  final String? email;
  final String? doorNo;
  final String addressLine1;
  final String? addressLine2;
  final String? landmark;
  final String city;
  final String state;
  final String pincode;
  final String emergencyContactName;
  final String emergencyContactMobile;
  final DateTime joiningDate;
  final UserStatus status;
  final String? occupation;
  final String? organization;
  final String? sourceOfDiscovery;
  final String? referredByPersonCode;
  final String? referredByName;
  final String? specialization;
  final bool hasPhoto;
  final String? currentPhotoId;
  final DateTime updatedAt;

  bool get isActive => status == UserStatus.active;
  String get fullName => '${namePrefix.label}. $name';

  String get fullAddress => [
    doorNo,
    addressLine1,
    addressLine2,
    landmark,
    city,
    state,
    pincode,
  ].where((e) => e != null && e.isNotEmpty).join(', ');

  factory User.fromJson(Map<String, dynamic> j) => User(
    role: Role.fromApi(j['role']),
    personCode: j['personCode'],
    displayCode: j['displayCode'],
    namePrefix: NamePrefix.fromApi(j['namePrefix']),
    name: j['name'],
    gender: Gender.fromApi(j['gender']),
    bloodGroup: j['bloodGroup'],
    dateOfBirth: _date(j['dateOfBirth'])!,
    age: j['age'],
    mobile: j['mobile'],
    email: j['email'],
    doorNo: j['doorNo'],
    addressLine1: j['addressLine1'],
    addressLine2: j['addressLine2'],
    landmark: j['landmark'],
    city: j['city'],
    state: j['state'],
    pincode: j['pincode'],
    emergencyContactName: j['emergencyContactName'],
    emergencyContactMobile: j['emergencyContactMobile'],
    joiningDate: _date(j['joiningDate'])!,
    status: UserStatus.fromApi(j['status']),
    occupation: j['occupation'],
    organization: j['organization'],
    sourceOfDiscovery: j['sourceOfDiscovery'],
    referredByPersonCode: j['referredByPersonCode'],
    referredByName: j['referredByName'],
    specialization: j['specialization'],
    hasPhoto: j['hasPhoto'] ?? false,
    currentPhotoId: j['currentPhotoId'],
    updatedAt: DateTime.parse(j['updatedAt']),
  );
}

/// Request body for create (wrapped with role) and update.
class UserDetails {
  UserDetails({
    required this.namePrefix,
    required this.name,
    required this.gender,
    required this.bloodGroup,
    required this.dateOfBirth,
    required this.mobile,
    this.email,
    this.doorNo,
    required this.addressLine1,
    this.addressLine2,
    this.landmark,
    required this.city,
    required this.state,
    required this.pincode,
    required this.emergencyContactName,
    required this.emergencyContactMobile,
    this.joiningDate,
    this.occupation,
    this.organization,
    this.sourceOfDiscovery,
    this.referredByPersonCode,
    this.referredByName,
    this.specialization,
  });

  final NamePrefix namePrefix;
  final String name;
  final Gender gender;
  final String bloodGroup;
  final DateTime dateOfBirth;
  final String mobile;
  final String? email;
  final String? doorNo;
  final String addressLine1;
  final String? addressLine2;
  final String? landmark;
  final String city;
  final String state;
  final String pincode;
  final String emergencyContactName;
  final String emergencyContactMobile;
  final DateTime? joiningDate;
  final String? occupation;
  final String? organization;
  final String? sourceOfDiscovery;
  final String? referredByPersonCode;
  final String? referredByName;
  final String? specialization;

  Map<String, dynamic> toJson() => {
    'namePrefix': namePrefix.api,
    'name': name,
    'gender': gender.api,
    'bloodGroup': bloodGroup,
    'dateOfBirth': _ymd(dateOfBirth),
    'mobile': mobile,
    'email': email,
    'doorNo': doorNo,
    'addressLine1': addressLine1,
    'addressLine2': addressLine2,
    'landmark': landmark,
    'city': city,
    'state': state,
    'pincode': pincode,
    'emergencyContactName': emergencyContactName,
    'emergencyContactMobile': emergencyContactMobile,
    'joiningDate': joiningDate == null ? null : _ymd(joiningDate!),
    'occupation': occupation,
    'organization': organization,
    'sourceOfDiscovery': sourceOfDiscovery,
    'referredByPersonCode': referredByPersonCode,
    'referredByName': referredByName,
    'specialization': specialization,
  };
}

class UserStats {
  UserStats(this.total, this.members, this.staff, this.trainers, this.inactive);
  final int total, members, staff, trainers, inactive;

  factory UserStats.fromJson(Map<String, dynamic> j) => UserStats(
    j['total'],
    j['members'],
    j['staff'],
    j['trainers'],
    j['inactive'],
  );
}

class PhotoInfo {
  PhotoInfo(this.photoId, this.current, this.sizeBytes, this.createdAt);
  final String photoId;
  final bool current;
  final int sizeBytes;
  final DateTime createdAt;

  factory PhotoInfo.fromJson(Map<String, dynamic> j) => PhotoInfo(
    j['photoId'],
    j['current'],
    j['sizeBytes'],
    DateTime.parse(j['createdAt']),
  );
}

class PageResult<T> {
  PageResult(this.items, this.page, this.totalPages, this.totalElements);
  final List<T> items;
  final int page;
  final int totalPages;
  final int totalElements;

  /// Spring Boot 4 serialises Page as {content, page:{size,number,totalElements,totalPages}}
  /// (VIA_DTO); older format has the fields at the top level. Support both.
  factory PageResult.fromJson(
    Map<String, dynamic> j,
    T Function(Map<String, dynamic>) f,
  ) {
    final meta = (j['page'] is Map) ? j['page'] as Map<String, dynamic> : j;
    return PageResult(
      (j['content'] as List).map((e) => f(e as Map<String, dynamic>)).toList(),
      meta['number'] ?? 0,
      meta['totalPages'] ?? 1,
      meta['totalElements'] ?? 0,
    );
  }
}
