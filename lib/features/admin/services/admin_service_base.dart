import 'package:supabase_flutter/supabase_flutter.dart';

/// A friendly error thrown by the admin services.
class AdminServiceException implements Exception {
  AdminServiceException(this.message, {this.code});

  final String message;
  final String? code;

  bool get isPermissionError => code == '42501';

  @override
  String toString() => message;

  factory AdminServiceException.from(Object error) {
    if (error is AdminServiceException) return error;

    if (error is PostgrestException) {
      switch (error.code) {
        case '42501':
          return AdminServiceException(
            'Permission denied by the database. Make sure you are logged in '
                'as an active admin and that this action is allowed for admins.',
            code: error.code,
          );
        case '23503':
          return AdminServiceException(
            'This item is used by other records (bookings, events, '
                'subscriptions...) so it cannot be deleted. Deactivate it instead.',
            code: error.code,
          );
        case '23505':
          return AdminServiceException(
            'An item with the same unique value (name / code) already exists.',
            code: error.code,
          );
        case '23514':
        case '23502':
        case '22P02':
        case '22007':
          return AdminServiceException(
            'Invalid data. Please check the values and try again.',
            code: error.code,
          );
        default:
          return AdminServiceException(error.message, code: error.code);
      }
    }

    if (error is AuthException) {
      return AdminServiceException(
        'Your session has expired. Please log in again.',
        code: error.statusCode,
      );
    }

    return AdminServiceException(
      'Could not connect. Check your internet and try again.',
    );
  }
}

/// Shared helpers used by all admin services.
class AdminServiceBase {
  AdminServiceBase._();

  static SupabaseClient get client => Supabase.instance.client;

  static void requireSession() {
    if (client.auth.currentUser == null) {
      throw AdminServiceException(
        'Your session has expired. Please log in again.',
      );
    }
  }

  static Future<T> guard<T>(Future<T> Function() action) async {
    requireSession();
    try {
      return await action();
    } catch (e) {
      throw AdminServiceException.from(e);
    }
  }

  /// PostgREST returns at most 1000 rows per request; this loops pages.
  static Future<List<Map<String, dynamic>>> fetchAllPages(
      PostgrestTransformBuilder<PostgrestList> Function() build, {
        int pageSize = 1000,
      }) async {
    final all = <Map<String, dynamic>>[];
    var from = 0;
    while (true) {
      final page = await build().range(from, from + pageSize - 1);
      all.addAll(page);
      if (page.length < pageSize) break;
      from += pageSize;
    }
    return all;
  }

  static String sqlDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  static String sanitizeSearch(String input) =>
      input.trim().replaceAll(RegExp(r'[,()%*\\]'), ' ').trim();
}