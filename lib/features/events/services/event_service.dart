import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/event_model.dart';
import '../models/event_registration_model.dart';

class EventServiceException implements Exception {
  final String message;
  const EventServiceException(this.message);

  @override
  String toString() => message;
}

class EventService {
  EventService._();

  static final EventService instance = EventService._();

  static const String _bucket = 'event-images';

  SupabaseClient get _client => Supabase.instance.client;

  void _ensureAuthenticated() {
    if (_client.auth.currentUser == null) {
      throw const EventServiceException(
        'Please log in to view and register for club events.',
      );
    }
  }

  /// Resolves a public Storage URL for [imagePath] in `event-images`.
  String? resolveImageUrl(String? imagePath) {
    if (imagePath == null) return null;
    final trimmed = imagePath.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    try {
      return _client.storage.from(_bucket).getPublicUrl(trimmed);
    } catch (_) {
      return null;
    }
  }

  /// Calls `get_published_events()` RPC.
  Future<List<ClubEvent>> fetchPublishedEvents() async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc('get_published_events');
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (row) => ClubEvent.fromJson(
              row,
              imageUrl: resolveImageUrl(row['image_path'] as String?),
            ),
          )
          .toList();
    } on EventServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw EventServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const EventServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const EventServiceException(
        'Unable to load club events right now. Please try again.',
      );
    }
  }

  /// Calls `get_event_details(BIGINT)` RPC.
  Future<ClubEvent> fetchEventDetails(int eventId) async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc(
        'get_event_details',
        params: {'p_event_id': eventId},
      );

      final list = (rows as List<dynamic>).cast<Map<String, dynamic>>();
      if (list.isEmpty) {
        throw const EventServiceException(
          'This event is no longer available.',
        );
      }

      final row = list.first;
      return ClubEvent.fromJson(
        row,
        imageUrl: resolveImageUrl(row['image_path'] as String?),
      );
    } on EventServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw EventServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const EventServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const EventServiceException(
        'Unable to load event details. Please try again.',
      );
    }
  }

  /// Calls `register_for_event(BIGINT)` RPC.
  Future<void> registerForEvent(int eventId) async {
    _ensureAuthenticated();
    try {
      await _client.rpc(
        'register_for_event',
        params: {'p_event_id': eventId},
      );
    } on EventServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw EventServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const EventServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const EventServiceException(
        'Unable to register for this event. Please try again.',
      );
    }
  }

  /// Calls `get_my_event_registrations()` RPC.
  Future<List<EventRegistration>> fetchMyRegistrations() async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc('get_my_event_registrations');
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (row) => EventRegistration.fromJson(
              row,
              eventImageUrl:
                  resolveImageUrl(row['event_image_path'] as String?),
            ),
          )
          .toList();
    } on EventServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw EventServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const EventServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const EventServiceException(
        'Unable to load your event registrations. Please try again.',
      );
    }
  }

  /// Calls `cancel_my_event_registration(UUID)` RPC.
  Future<void> cancelRegistration(String registrationId) async {
    _ensureAuthenticated();
    try {
      await _client.rpc(
        'cancel_my_event_registration',
        params: {'p_registration_id': registrationId},
      );
    } on EventServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw EventServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const EventServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const EventServiceException(
        'Unable to cancel your registration. Please try again.',
      );
    }
  }

  String _mapPostgrestError(PostgrestException e) {
    final lower = e.message.toLowerCase();

    if (lower.contains('authentication required')) {
      return 'Your session has expired. Please log in again.';
    }
    if (lower.contains('already registered') || e.code == '23505') {
      return 'You are already registered for this event.';
    }
    if (lower.contains('capacity is full')) {
      return 'Sorry, this event has reached maximum capacity.';
    }
    if (lower.contains('already started')) {
      return 'This action is no longer available because the event has already started.';
    }
    if (lower.contains('not open for registration')) {
      return 'Registration is currently closed for this event.';
    }
    if (lower.contains('event not found') || lower.contains('does not exist')) {
      return 'Event was not found.';
    }
    if (lower.contains('already cancelled')) {
      return 'This registration has already been cancelled.';
    }
    if (lower.contains('not authorized')) {
      return 'You are not authorized to modify this registration.';
    }
    if (lower.contains('only active registrations')) {
      return 'This registration cannot be cancelled.';
    }
    if (lower.contains('registration not found')) {
      return 'Registration record was not found.';
    }
    if (lower.contains('account is not active')) {
      return 'Your membership account is not active.';
    }
    if (e.code == '42501' || lower.contains('permission denied')) {
      return 'You do not have permission to perform this action.';
    }
    return 'Something went wrong with your event request. Please try again.';
  }
}
