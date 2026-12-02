import 'package:flutter/material.dart';

/// A row of `public.membership_plans`, plus display-only details
/// (tagline, features, icon) that are not stored in the database.
class MembershipPlan {
  const MembershipPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.durationDays,
    required this.guestPassesPerMonth,
    this.isActive = true,
  });

  final int id;
  final String name;
  final double price;
  final int durationDays;
  final int guestPassesPerMonth;
  final bool isActive;

  factory MembershipPlan.fromJson(Map<String, dynamic> json) {
    return MembershipPlan(
      id: (json['id'] as num).toInt(),
      name: (json['plan_name'] as String?) ?? 'Membership',
      price: _toDouble(json['price']),
      durationDays: (json['duration_days'] as num?)?.toInt() ?? 30,
      guestPassesPerMonth:
          (json['max_guests_per_month'] as num?)?.toInt() ?? 0,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Display helpers
  // ---------------------------------------------------------------------------

  _PlanPresentation get _presentation =>
      _presentations[name.toLowerCase()] ?? _PlanPresentation.fallback;

  String get tagline => _presentation.tagline;
  List<String> get features => [
        '$guestPassesPerMonth guest '
            '${guestPassesPerMonth == 1 ? 'pass' : 'passes'} per month',
        ..._presentation.features,
      ];
  IconData get icon => _presentation.icon;
  bool get isPopular => _presentation.isPopular;

  /// Approximate number of months (30 days each).
  double get months => durationDays / 30;

  double get monthlyPrice => price / months;

  String get durationLabel {
    switch (durationDays) {
      case 30:
        return '1 Month';
      case 90:
        return '3 Months';
      case 180:
        return '6 Months';
      case 365:
        return '1 Year';
    }
    if (durationDays % 30 == 0) return '${durationDays ~/ 30} Months';
    return '$durationDays Days';
  }

  /// How much this plan saves vs. paying [base] (usually Monthly) for the
  /// same number of days. Returns 0 if there is no saving.
  double savingsComparedTo(MembershipPlan base) {
    if (base.durationDays <= 0) return 0;
    final pricePerDay = base.price / base.durationDays;
    final saving = (pricePerDay * durationDays - price).roundToDouble();
    return saving > 0 ? saving : 0;
  }
}

class _PlanPresentation {
  const _PlanPresentation({
    required this.tagline,
    required this.features,
    required this.icon,
    this.isPopular = false,
  });

  final String tagline;
  final List<String> features;
  final IconData icon;
  final bool isPopular;

  static const fallback = _PlanPresentation(
    tagline: 'Full club access',
    features: ['Gym & fitness floor access', 'Book club facilities'],
    icon: Icons.card_membership_outlined,
  );
}

/// Keyed by lower-case plan_name.
const Map<String, _PlanPresentation> _presentations = {
  'monthly': _PlanPresentation(
    tagline: 'Flexible access, renew month by month',
    icon: Icons.bolt_outlined,
    features: [
      'Gym & fitness floor access',
      'Swimming pool access',
      'Book club facilities',
    ],
  ),
  'quarterly': _PlanPresentation(
    tagline: 'Our most popular plan',
    icon: Icons.local_fire_department_outlined,
    isPopular: true,
    features: [
      'Everything in Monthly',
      'Access to all club events',
      'Locker room access',
    ],
  ),
  'semi-annual': _PlanPresentation(
    tagline: 'Six months of full club access',
    icon: Icons.workspace_premium_outlined,
    features: [
      'Everything in Quarterly',
      'Tennis & padel court access',
      'Thermal spa access',
    ],
  ),
  'annual': _PlanPresentation(
    tagline: 'Best value for committed members',
    icon: Icons.diamond_outlined,
    features: [
      'Everything in Semi-Annual',
      'Free personal training session',
      'Priority event registration',
    ],
  ),
};
