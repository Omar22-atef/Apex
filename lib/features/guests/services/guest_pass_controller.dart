import 'package:flutter/foundation.dart';

import '../../subscriptions/models/subscription_model.dart';
import '../../subscriptions/services/membership_controller.dart';
import '../models/guest_pass_model.dart';
import 'guest_pass_repository.dart';

class GuestPassController extends ChangeNotifier {
  GuestPassController._();

  static final GuestPassController instance = GuestPassController._();

  final GuestPassRepository _repository = GuestPassRepository();

  final List<GuestPassRecord> _history = [];

  bool _isLoading = false;
  bool _isCreating = false;
  bool _hasLoaded = false;

  String? _errorMessage;

  Future<void>? _loadFuture;

  SubscriptionRecord? get _activeSubscription {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final subscription in MembershipController.instance.history) {
      if (subscription.covers(today)) {
        return subscription;
      }
    }

    return null;
  }

  bool get hasActiveMembership => _activeSubscription != null;

  String get membershipPlanName =>
      _activeSubscription?.plan.name ?? 'No active membership';

  // Read the allowance directly from membership_plans.max_guests_per_month.
  int get totalPasses => _activeSubscription?.plan.guestPassesPerMonth ?? 0;

  // Calculates the monthly quota window using the subscription start date.
  // Example: a subscription starting on January 15 resets on February 15.
  DateTime _monthlyAnniversary(DateTime anchor, int monthOffset) {
    final targetMonth = DateTime(anchor.year, anchor.month + monthOffset, 1);

    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;

    final day = anchor.day <= lastDay ? anchor.day : lastDay;

    return DateTime(targetMonth.year, targetMonth.month, day);
  }

  ({DateTime start, DateTime endExclusive})? get _currentQuotaWindow {
    final subscription = _activeSubscription;
    if (subscription == null) return null;

    final anchor = subscription.periodStart;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    var monthOffset =
        (today.year - anchor.year) * 12 + today.month - anchor.month;

    var start = _monthlyAnniversary(anchor, monthOffset);

    if (today.isBefore(start)) {
      monthOffset--;
      start = _monthlyAnniversary(anchor, monthOffset);
    }

    final nextStart = _monthlyAnniversary(anchor, monthOffset + 1);

    // periodEnd is inclusive, so add one day for the exclusive boundary.
    final subscriptionEndExclusive = DateTime(
      subscription.periodEnd.year,
      subscription.periodEnd.month,
      subscription.periodEnd.day + 1,
    );

    final endExclusive = nextStart.isBefore(subscriptionEndExclusive)
        ? nextStart
        : subscriptionEndExclusive;

    return (start: start, endExclusive: endExclusive);
  }

  int get usedPasses {
    final window = _currentQuotaWindow;
    if (window == null) return 0;

    return _history.where((record) {
      return !record.createdAt.isBefore(window.start) &&
          record.createdAt.isBefore(window.endExclusive);
    }).length;
  }

  int get remainingPasses {
    return (totalPasses - usedPasses).clamp(0, totalPasses).toInt();
  }

  bool get canGenerate =>
      _hasLoaded && hasActiveMembership && remainingPasses > 0;

  DateTime? get nextQuotaResetDate {
    final subscription = _activeSubscription;
    final window = _currentQuotaWindow;

    if (subscription == null || window == null) return null;

    final subscriptionEndExclusive = DateTime(
      subscription.periodEnd.year,
      subscription.periodEnd.month,
      subscription.periodEnd.day + 1,
    );

    if (!window.endExclusive.isBefore(subscriptionEndExclusive)) {
      return null;
    }

    return window.endExclusive;
  }

  String get quotaCycleLabel {
    if (!hasActiveMembership) return 'No active membership';

    final nextReset = nextQuotaResetDate;

    if (nextReset != null) {
      return 'Resets ${_formatDate(nextReset)}';
    }

    return 'Membership ends ${_formatDate(_activeSubscription!.periodEnd)}';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // Kept because the existing route arguments use it.
  int get nextSequence => _history.length + 1;

  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;

  List<GuestPassRecord> get history => List.unmodifiable(_history);

  Future<void> loadHistory({bool forceRefresh = false}) {
    if (_loadFuture != null) {
      return _loadFuture!;
    }

    if (_hasLoaded && !forceRefresh) {
      return Future<void>.value();
    }

    final future = _fetchHistory();
    _loadFuture = future;

    return future.whenComplete(() {
      _loadFuture = null;
    });
  }

  Future<void> _fetchHistory() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Refresh the current plan and subscription information first.
      await MembershipController.instance.load(force: true);

      final rows = await _repository.getMyGuestInvitations();
      final records = rows.map((row) => GuestPassRecord.fromMap(row)).toList();

      _history
        ..clear()
        ..addAll(records);

      _hasLoaded = true;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<GuestPrivilegeOption>> loadAvailableGuestAccessOptions() {
    return _repository.getAvailableGuestAccessOptions();
  }

  Future<GuestPassRecord> issuePass({
    required String guestName,
    required String email,
    required String phoneNumber,
    required DateTime visitDate,
    required List<String> clearedZones,
  }) async {
    if (!_hasLoaded) {
      await loadHistory();
    }

    if (!_hasLoaded) {
      throw StateError(
        _errorMessage ?? 'Could not load guest invitation history.',
      );
    }

    if (!canGenerate) {
      throw StateError('No complimentary guest passes remaining.');
    }

    if (_isCreating) {
      throw StateError('A guest invitation is already being created.');
    }

    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final row = await _repository.createGuestInvitation(
        guestName: guestName,
        guestEmail: email,
        guestPhone: phoneNumber,
        visitDate: visitDate,
        clearedZones: clearedZones,
      );

      final newRecord = GuestPassRecord.fromMap(row);

      // remainingPasses updates automatically because it is calculated
      // from the invitation history.
      _history.insert(0, newRecord);

      return newRecord;
    } catch (error) {
      _errorMessage = error.toString();
      rethrow;
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }
}
