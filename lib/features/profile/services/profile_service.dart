import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/membership_summary.dart';

class ProfileService {
  ProfileService._();

  static SupabaseClient get _client => Supabase.instance.client;

  /// Latest subscription of the logged-in member, or null if none.
  /// RLS makes sure a member can only read their own subscriptions.
  static Future<MembershipSummary?> fetchCurrentMembership() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final row = await _client
        .from('subscriptions')
        .select('start_date, end_date, membership_plans(plan_name)')
        .eq('user_id', user.id)
        .order('end_date', ascending: false)
        .limit(1)
        .maybeSingle();

    if (row == null) return null;
    return MembershipSummary.fromJson(row);
  }
}