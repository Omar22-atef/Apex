import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/app_date_utils.dart';
import '../../notifications/services/notification_controller.dart';
import '../models/membership_plan_model.dart';
import '../models/subscription_model.dart';
import 'membership_service.dart';

/// Membership state for all membership screens (plans, details, renewal,
/// history). Screens listen to it with `ListenableBuilder`.
class MembershipController extends ChangeNotifier {
  MembershipController._() {
    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) clear();
    });
  }

  static final MembershipController instance = MembershipController._();

  final MembershipService _service = MembershipService.instance;
  // ignore: unused_field
  late final StreamSubscription<AuthState> _authSubscription;

  List<MembershipPlan> _plans = [];
  List<SubscriptionRecord> _history = [];
  Membership? _membership;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;

  List<MembershipPlan> get plans => List.unmodifiable(_plans);

  /// Newest first.
  List<SubscriptionRecord> get history => List.unmodifiable(_history);
  Membership? get membership => _membership;
  MembershipStatus get status => _membership?.status ?? MembershipStatus.none;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;

  /// Loads plans + subscriptions + member info.
  /// Without [force], it only loads the first time.
  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _service.fetchPlans(),
        _service.fetchMySubscriptions(),
        _service.fetchMemberInfo(),
      ]);
      _plans = results[0] as List<MembershipPlan>;
      _history = _withActions(results[1] as List<SubscriptionRecord>);
      final info = results[2] as ({String fullName, String? membershipNumber});
      _membership = Membership.fromHistory(
        _history,
        memberName: info.fullName,
        membershipNumber: info.membershipNumber,
      );
      _hasLoaded = true;

      if (_membership?.status == MembershipStatus.expiringSoon) {
        final created = await _service.requestExpiryReminder();
        if (created) unawaited(NotificationController.instance.load());
      }
    } on MembershipServiceException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to load your membership. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() => load(force: true);

  void clear() {
    _plans = [];
    _history = [];
    _membership = null;
    _hasLoaded = false;
    _error = null;
    notifyListeners();
  }

  MembershipPlan? planById(int id) {
    for (final plan in _plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  SubscriptionRecord? recordForPayment(String paymentId) {
    for (final record in _history) {
      if (record.paymentId == paymentId) return record;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Expiry calculation (same rules as finalize_stripe_payment in SQL)
  // ---------------------------------------------------------------------------

  /// When a newly paid period would start:
  /// - still active   -> the day after the current expiry (no lost days)
  /// - expired / none -> today
  DateTime get nextPeriodStart {
    final today = AppDateUtils.today();
    final current = _membership;
    if (current != null && !current.expiryDate.isBefore(today)) {
      final e = current.expiryDate;
      return DateTime(e.year, e.month, e.day + 1);
    }
    return today;
  }

  /// The expiry date (inclusive) the member would get after paying for [plan].
  DateTime calculateNewExpiry(MembershipPlan plan) {
    final s = nextPeriodStart;
    // DateTime(y, m, d + n) is DST-safe (adding a Duration is not).
    return DateTime(s.year, s.month, s.day + plan.durationDays - 1);
  }

  /// Extra days of access [plan] adds.
  int daysAddedBy(MembershipPlan plan) => plan.durationDays;

  SubscriptionAction actionFor(MembershipPlan plan) {
    final current = _membership;
    if (current == null) return SubscriptionAction.newSubscription;
    if (current.plan.id == plan.id) return SubscriptionAction.renewal;
    return SubscriptionAction.planChange;
  }

  /// Fills [SubscriptionRecord.action] from the previous_subscription_id chain.
  List<SubscriptionRecord> _withActions(List<SubscriptionRecord> records) {
    final byId = {for (final r in records) r.id: r};
    return records.map((r) {
      final previous = r.previousSubscriptionId == null
          ? null
          : byId[r.previousSubscriptionId];
      final action = r.previousSubscriptionId == null
          ? SubscriptionAction.newSubscription
          : (previous == null || previous.plan.id == r.plan.id)
              ? SubscriptionAction.renewal
              : SubscriptionAction.planChange;
      return r.copyWith(action: action);
    }).toList();
  }
}
