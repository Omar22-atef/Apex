enum MemberRole { member, admin }

/// One row of the `profiles` table + the user's email from Supabase Auth.
class Member {
  const Member({
    required this.id,
    required this.fullName,
    required this.email,
    required this.joinDate,
    this.phone,
    this.membershipNumber,
    this.imagePath,
    this.role = MemberRole.member,
    this.accountStatus = 'active',
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String? membershipNumber;
  final String? imagePath;
  final MemberRole role;
  final String accountStatus; // active / inactive / suspended
  final DateTime joinDate;

  bool get isAdmin => role == MemberRole.admin;
  bool get isAccountActive => accountStatus == 'active';

  /// "Mahmoud Ali" -> "MA"
  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Builds a Member from a `profiles` row (Supabase returns snake_case).
  factory Member.fromProfile(
      Map<String, dynamic> json, {
        required String email,
      }) {
    return Member(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?) ?? 'New Member',
      email: email,
      phone: json['phone'] as String?,
      membershipNumber: json['membership_number'] as String?,
      imagePath: json['image_path'] as String?,
      role: json['role'] == 'admin' ? MemberRole.admin : MemberRole.member,
      accountStatus: (json['account_status'] as String?) ?? 'active',
      joinDate: DateTime.parse(json['created_at'] as String),
    );
  }

  Member copyWith({
    String? fullName,
    String? email,
    String? phone,
  }) {
    return Member(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      membershipNumber: membershipNumber,
      imagePath: imagePath,
      role: role,
      accountStatus: accountStatus,
      joinDate: joinDate,
    );
  }
}