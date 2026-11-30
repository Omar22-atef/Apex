import '../../../core/utils/app_date_utils.dart';

enum MembershipSummaryStatus {
  active('Active'),
  expired('Expired'),
  none('No membership');

  const MembershipSummaryStatus(this.label);
  final String label;
}

/// The member's latest subscription
/// (`subscriptions` joined with `membership_plans`).
class MembershipSummary {
  const MembershipSummary({
    required this.planName,
    required this.startDate,
    required this.endDate,
  });

  final String planName;
  final DateTime startDate;
  final DateTime endDate;

  /// end_date is inclusive: valid until the end of that day.
  bool get isActive => !endDate.isBefore(AppDateUtils.today());

  MembershipSummaryStatus get status => isActive
      ? MembershipSummaryStatus.active
      : MembershipSummaryStatus.expired;

  int get daysRemaining =>
      isActive ? AppDateUtils.daysBetween(AppDateUtils.today(), endDate) : 0;

  factory MembershipSummary.fromJson(Map<String, dynamic> json) {
    final plan = json['membership_plans'] as Map<String, dynamic>?;
    return MembershipSummary(
      planName: (plan?['plan_name'] as String?) ?? 'Membership',
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
    );
  }
}