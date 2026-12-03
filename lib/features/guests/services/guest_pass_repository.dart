import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';

import '../models/guest_pass_model.dart';

class GuestPassRepository {
  GuestPassRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String _table = 'guest_invitations';

  /// Returns the authenticated member's ID.
  String get _currentMemberId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw StateError('You must be signed in to manage guest invitations.');
    }

    return user.id;
  }

  /// Converts DateTime to PostgreSQL DATE format (YYYY-MM-DD).
  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  /// Creates a guest invitation and returns the inserted database row.
  ///
  /// The database generates:
  /// - id
  /// - invitation_code
  /// - qr_token
  /// - status
  /// - created_at
  /// - expires_at
  Future<Map<String, dynamic>> createGuestInvitation({
    required String guestName,
    required String guestEmail,
    required String guestPhone,
    required DateTime visitDate,
    required List<String> clearedZones,
  }) async {
    final memberId = _currentMemberId;

    if (guestName.trim().isEmpty) {
      throw ArgumentError('Guest name cannot be empty.');
    }

    if (guestEmail.trim().isEmpty) {
      throw ArgumentError('Guest email cannot be empty.');
    }

    if (guestPhone.trim().isEmpty) {
      throw ArgumentError('Guest phone cannot be empty.');
    }

    if (clearedZones.isEmpty) {
      throw ArgumentError('At least one access zone must be selected.');
    }

    final response = await _client
        .from(_table)
        .insert({
          'member_id': memberId,
          'guest_name': guestName.trim(),
          'guest_email': guestEmail.trim(),
          'guest_phone': guestPhone.trim(),
          'visit_date': _formatDate(visitDate),
          'cleared_zones': clearedZones,
        })
        .select()
        .single();

    return Map<String, dynamic>.from(response);
  }

  /// Retrieves all invitations belonging to the authenticated member.
  Future<List<Map<String, dynamic>>> getMyGuestInvitations() async {
    final memberId = _currentMemberId;

    final response = await _client
        .from(_table)
        .select()
        .eq('member_id', memberId)
        .order('created_at', ascending: false);

    return response.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Retrieves one invitation belonging to the authenticated member.
  Future<Map<String, dynamic>?> getGuestInvitationById(
    String invitationId,
  ) async {
    final memberId = _currentMemberId;

    final response = await _client
        .from(_table)
        .select()
        .eq('id', invitationId)
        .eq('member_id', memberId)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return Map<String, dynamic>.from(response);
  }

  Future<List<GuestPrivilegeOption>> getAvailableGuestAccessOptions() async {
    final today = _formatDate(DateTime.now());

    // 1. Load active facilities.
    final facilityRows = await _client
        .from('facilities')
        .select('id, name, description')
        .eq('is_active', true)
        .order('name');

    final facilityNames = <int, String>{};

    final options = <GuestPrivilegeOption>[];

    for (final row in facilityRows) {
      final id = (row['id'] as num).toInt();
      final name = row['name'] as String;
      final description = (row['description'] as String?)?.trim() ?? '';

      facilityNames[id] = name;

      options.add(
        GuestPrivilegeOption(
          source: GuestAccessSource.facility,
          sourceId: id,
          title: name,
          subtitle: description.isEmpty
              ? 'Available club facility'
              : description,
          icon: Icons.meeting_room_outlined,
        ),
      );
    }

    // 2. Load published events that have not already passed.
    final eventRows = await _client
        .from('events')
        .select(
          'id, title, description, event_date, '
          'start_time, end_time, facility_id',
        )
        .eq('status', 'published')
        .gte('event_date', today)
        .order('event_date', ascending: true)
        .order('start_time', ascending: true);

    for (final row in eventRows) {
      final id = (row['id'] as num).toInt();
      final title = row['title'] as String;

      final eventDate = _formatEventDate(row['event_date'] as String);

      final startTime = _formatTime(row['start_time'] as String);

      final endTime = _formatTime(row['end_time'] as String);

      final facilityId = (row['facility_id'] as num?)?.toInt();

      final facilityName = facilityNames[facilityId];

      final locationText = facilityName == null ? '' : ' • $facilityName';

      options.add(
        GuestPrivilegeOption(
          source: GuestAccessSource.event,
          sourceId: id,
          title: title,
          subtitle: '$eventDate • $startTime - $endTime$locationText',
          icon: Icons.event_available_outlined,
        ),
      );
    }

    return options;
  }

  Future<Map<String, dynamic>> getCurrentMemberProfile() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    final profile = await _client
        .from('profiles')
        .select('full_name, membership_number')
        .eq('id', user.id)
        .single();

    return profile;
  }

  String _formatEventDate(String value) {
    final date = DateTime.parse(value);

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  String _formatTime(String value) {
    final parts = value.split(':');

    if (parts.length >= 2) {
      return '${parts[0]}:${parts[1]}';
    }

    return value;
  }
}
