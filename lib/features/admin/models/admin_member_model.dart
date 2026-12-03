/// A member row for the admin screens (table: profiles + latest subscription).
class AdminMember {
  const AdminMember({
    required this.id,
    required this.fullName,
    required this.accountStatus,
    this.phone,
    this.membershipNumber,
    this.imagePath,
    this.createdAt,
    this.planName,
    this.subscriptionEnd,
  });

  final String id;
  final String fullName;
  final String? phone;
  final String? membershipNumber;
  final String? imagePath;

  /// 'active' | 'inactive' | 'suspended'
  final String accountStatus;
  final DateTime? createdAt;

  /// Latest subscription info (null when the member never subscribed).
  final String? planName;
  final DateTime? subscriptionEnd;

  bool get isSuspended => accountStatus == 'suspended';

  bool get hasValidSubscription {
    final end = subscriptionEnd;
    if (end == null) return false;
    final now = DateTime.now();
    return !end.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Active = active account + subscription with end_date >= today.
  bool get isActiveMember => accountStatus == 'active' && hasValidSubscription;

  /// Expired = active account with no valid subscription.
  bool get isExpiredMember => accountStatus == 'active' && !hasValidSubscription;

  /// Expects a profiles row, optionally with embedded
  /// `subscriptions(end_date, membership_plans(plan_name))`.
  factory AdminMember.fromMap(Map<String, dynamic> m) {
    String? plan;
    DateTime? end;
    final subs = m['subscriptions'];
    if (subs is List && subs.isNotEmpty) {
      Map<String, dynamic>? latest;
      DateTime? latestEnd;
      for (final s in subs.cast<Map<String, dynamic>>()) {
        final e = DateTime.tryParse('${s['end_date']}');
        if (e == null) continue;
        if (latestEnd == null || e.isAfter(latestEnd)) {
          latest = s;
          latestEnd = e;
        }
      }
      if (latest != null) {
        end = latestEnd;
        final p = latest['membership_plans'];
        if (p is Map) plan = p['plan_name'] as String?;
      }
    }
    return AdminMember(
      id: m['id'] as String,
      fullName: (m['full_name'] as String?) ?? '',
      phone: m['phone'] as String?,
      membershipNumber: m['membership_number'] as String?,
      imagePath: m['image_path'] as String?,
      accountStatus: (m['account_status'] as String?) ?? 'active',
      createdAt: DateTime.tryParse('${m['created_at']}'),
      planName: plan,
      subscriptionEnd: end,
    );
  }
}