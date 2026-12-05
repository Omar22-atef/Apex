import '../../../core/utils/app_date_utils.dart';
import 'membership_plan_model.dart';

/// Overall state of the member's membership.
enum MembershipStatus {
  active('Active'),
  expiringSoon('Expiring Soon'),
  expired('Expired'),
  none('No Membership');

  const MembershipStatus(this.label);
  final String label;
}

/// Why a subscription period was created.
enum SubscriptionAction {
  newSubscription('New Subscription'),
  renewal('Renewal'),
  upgrade('Upgrade'),
  planChange('Plan Change');

  const SubscriptionAction(this.label);
  final String label;
}

/// Where a subscription period sits relative to today.
enum SubscriptionPeriodStatus {
  active('Active'),
  scheduled('Scheduled'),
  completed('Completed');

  const SubscriptionPeriodStatus(this.label);
  final String label;
}

/// One row of `public.subscriptions` (joined with its plan and payment).
class SubscriptionRecord {
  const SubscriptionRecord({
    required this.id,
    required this.plan,
    required this.periodStart,
    required this.periodEnd,
    required this.createdAt,
    this.previousSubscriptionId,
    this.action = SubscriptionAction.newSubscription,
    this.paymentId,
    this.receiptNumber,
    this.amount,
  });

  final String id;
  final MembershipPlan plan;
  final DateTime periodStart;

  /// Inclusive: the membership is valid until the end of this day.
  final DateTime periodEnd;
  final DateTime createdAt;
  final String? previousSubscriptionId;
  final SubscriptionAction action;
  final String? paymentId;
  final String? receiptNumber;
  final double? amount;

  String get planId => '${plan.id}';
  String get planName => plan.name;

  String get referenceId =>
      'SUB-${(id.length >= 8 ? id.substring(0, 8) : id).toUpperCase()}';

  SubscriptionPeriodStatus get periodStatus {
    final today = AppDateUtils.today();
    if (today.isBefore(periodStart)) return SubscriptionPeriodStatus.scheduled;
    if (today.isAfter(periodEnd)) return SubscriptionPeriodStatus.completed;
    return SubscriptionPeriodStatus.active;
  }

  bool covers(DateTime day) =>
      !day.isBefore(periodStart) && !day.isAfter(periodEnd);

  SubscriptionRecord copyWith({SubscriptionAction? action}) {
    return SubscriptionRecord(
      id: id,
      plan: plan,
      periodStart: periodStart,
      periodEnd: periodEnd,
      createdAt: createdAt,
      previousSubscriptionId: previousSubscriptionId,
      action: action ?? this.action,
      paymentId: paymentId,
      receiptNumber: receiptNumber,
      amount: amount,
    );
  }

  /// Expects: `*, membership_plans(*), payments(id, amount, receipt_number, status)`
  factory SubscriptionRecord.fromJson(Map<String, dynamic> json) {
    final planJson = json['membership_plans'] as Map<String, dynamic>?;
    final payments = (json['payments'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final payment = payments.isEmpty ? null : payments.first;

    return SubscriptionRecord(
      id: json['id'].toString(),
      plan: planJson != null
          ? MembershipPlan.fromJson(planJson)
          : MembershipPlan(
              id: (json['plan_id'] as num).toInt(),
              name: 'Membership',
              price: 0,
              durationDays: 30,
              guestPassesPerMonth: 0,
            ),
      periodStart: DateTime.parse(json['start_date'] as String),
      periodEnd: DateTime.parse(json['end_date'] as String),
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '')
              ?.toLocal() ??
          DateTime.now(),
      previousSubscriptionId: json['previous_subscription_id'] as String?,
      paymentId: payment?['id']?.toString(),
      receiptNumber: payment?['receipt_number'] as String?,
      amount: payment == null
          ? null
          : (payment['amount'] is num
              ? (payment['amount'] as num).toDouble()
              : double.tryParse('${payment['amount']}')),
    );
  }
}

/// The member's membership, built from their subscription history.
class Membership {
  const Membership({
    required this.memberName,
    required this.plan,
    required this.memberSince,
    required this.currentPeriodStart,
    required this.expiryDate,
    this.membershipNumber,
  });

  /// A membership is "expiring soon" when this many days or fewer remain.
  static const int expiringSoonThresholdDays = 7;

  final String memberName;
  final String? membershipNumber;
  final MembershipPlan plan;
  final DateTime memberSince;
  final DateTime currentPeriodStart;

  /// Last day the membership is valid (inclusive), including renewals
  /// that were already paid for.
  final DateTime expiryDate;

  /// [history] must be sorted newest purchase first (created_at desc),
  /// so an upgrade that starts today wins over the period it replaced.
  static Membership? fromHistory(
    List<SubscriptionRecord> history, {
    required String memberName,
    String? membershipNumber,
  }) {
    if (history.isEmpty) return null;
    final today = AppDateUtils.today();

    // Latest end date = real expiry (a paid renewal may start later).
    final latest = history.reduce(
      (a, b) => a.periodEnd.isAfter(b.periodEnd) ? a : b,
    );
    final current = history.firstWhere(
      (r) => r.covers(today),
      orElse: () => latest,
    );
    final earliest = history.reduce(
      (a, b) => a.periodStart.isBefore(b.periodStart) ? a : b,
    );

    return Membership(
      memberName: memberName,
      membershipNumber: membershipNumber,
      plan: current.plan,
      memberSince: earliest.periodStart,
      currentPeriodStart: current.periodStart,
      expiryDate: latest.periodEnd,
    );
  }

  int get daysRemaining =>
      AppDateUtils.daysBetween(AppDateUtils.today(), expiryDate);

  MembershipStatus get status {
    if (daysRemaining < 0) return MembershipStatus.expired;
    if (daysRemaining <= expiringSoonThresholdDays) {
      return MembershipStatus.expiringSoon;
    }
    return MembershipStatus.active;
  }

  bool get isActive => status != MembershipStatus.expired;

  /// 0.0 at the start of the current period, 1.0 at expiry.
  double get periodProgress {
    final total = AppDateUtils.daysBetween(currentPeriodStart, expiryDate);
    if (total <= 0) return 1;
    final elapsed =
        AppDateUtils.daysBetween(currentPeriodStart, AppDateUtils.today());
    return (elapsed / total).clamp(0.0, 1.0).toDouble();
  }

  String get memberCardNumber =>
      (membershipNumber == null || membershipNumber!.isEmpty)
          ? 'SC-MEMBER'
          : membershipNumber!;
}
