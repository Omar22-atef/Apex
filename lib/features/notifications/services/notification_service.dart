import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_model.dart';

class NotificationServiceException implements Exception {
  const NotificationServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Notifications are created by the database (after payments, renewals,
/// bookings...). The app only reads them, marks them read and deletes them.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  SupabaseClient get _client => Supabase.instance.client;

  String _requireUserId() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const NotificationServiceException(
        'Your session has expired. Please log in again.',
      );
    }
    return user.id;
  }

  Future<List<AppNotification>> fetchMyNotifications() {
    return _guard('Unable to load notifications.', () async {
      final userId = _requireUserId();
      final rows = await _client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(100);
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(AppNotification.fromJson)
          .toList();
    });
  }

  Future<void> markAsRead(String id) {
    return _guard('Unable to update notification.', () async {
      _requireUserId();
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id);
    });
  }

  Future<void> markAllAsRead() {
    return _guard('Unable to update notifications.', () async {
      final userId = _requireUserId();
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
    });
  }

  Future<void> delete(String id) {
    return _guard('Unable to delete notification.', () async {
      _requireUserId();
      await _client.rpc(
        'delete_my_notification',
        params: {'p_notification_id': id},
      );
    });
  }

  Future<void> clearAll() {
    return _guard('Unable to clear notifications.', () async {
      _requireUserId();
      await _client.rpc('clear_my_notifications');
    });
  }

  Future<T> _guard<T>(String fallback, Future<T> Function() action) async {
    try {
      return await action();
    } on NotificationServiceException {
      rethrow;
    } on SocketException {
      throw const NotificationServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw NotificationServiceException(fallback);
    }
  }
}
