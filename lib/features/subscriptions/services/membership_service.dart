import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/membership_plan_model.dart';
import '../models/subscription_model.dart';

class MembershipServiceException implements Exception {
  const MembershipServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Reads membership data from Supabase.
/// Writes (new subscription / renewal) happen only through the Stripe
/// Edge Functions after a successful payment.
class MembershipService {
  MembershipService._();

  static final MembershipService instance = MembershipService._();

  SupabaseClient get _client => Supabase.instance.client;

  String _requireUserId() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const MembershipServiceException(
        'Your session has expired. Please log in again.',
      );
    }
    return user.id;
  }

  /// Active plans, shortest first.
  Future<List<MembershipPlan>> fetchPlans() {
    return _guard('Unable to load membership plans.', () async {
      _requireUserId();
      final rows = await _client
          .from('membership_plans')
          .select()
          .eq('is_active', true)
          .order('duration_days', ascending: true);
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(MembershipPlan.fromJson)
          .toList();
    });
  }

  /// All subscription periods of the logged-in member, newest first.
  Future<List<SubscriptionRecord>> fetchMySubscriptions() {
    return _guard('Unable to load your membership.', () async {
      final userId = _requireUserId();
      final rows = await _client
          .from('subscriptions')
          .select(
            '*, membership_plans(*), '
            'payments(id, amount, receipt_number, status)',
          )
          .eq('user_id', userId)
          // Newest purchase first: when two periods cover the same day
          // (an upgrade starts today), the newest one is the plan in effect.
          .order('created_at', ascending: false);
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(SubscriptionRecord.fromJson)
          .toList();
    });
  }

  /// Name and membership number shown on the membership card.
  Future<({String fullName, String? membershipNumber})> fetchMemberInfo() {
    return _guard('Unable to load your profile.', () async {
      final userId = _requireUserId();
      final row = await _client
          .from('profiles')
          .select('full_name, membership_number')
          .eq('id', userId)
          .maybeSingle();
      return (
        fullName: (row?['full_name'] as String?) ?? 'Club Member',
        membershipNumber: row?['membership_number'] as String?,
      );
    });
  }

  /// Asks the database to add a "membership expiring soon" notification
  /// if the membership ends within 7 days (only once per period).
  Future<bool> requestExpiryReminder() async {
    try {
      _requireUserId();
      final created = await _client.rpc('create_my_expiry_reminder');
      return created == true;
    } catch (_) {
      return false; // A reminder is a nice-to-have; never block the UI.
    }
  }

  Future<T> _guard<T>(String fallback, Future<T> Function() action) async {
    try {
      return await action();
    } on MembershipServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == '42501' ||
          e.message.toLowerCase().contains('permission denied')) {
        throw const MembershipServiceException(
          'You do not have permission to view this data.',
        );
      }
      throw MembershipServiceException(fallback);
    } on SocketException {
      throw const MembershipServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw MembershipServiceException(fallback);
    }
  }
}
