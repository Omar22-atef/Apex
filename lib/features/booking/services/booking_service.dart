import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/booking_model.dart';
import 'facility_service.dart';

class BookingServiceException implements Exception {
  final String message;
  const BookingServiceException(this.message);

  @override
  String toString() => message;
}

class BookingService {
  BookingService._();

  static final BookingService instance = BookingService._();

  SupabaseClient get _client => Supabase.instance.client;

  void _ensureAuthenticated() {
    if (_client.auth.currentUser == null) {
      throw const BookingServiceException(
        'Your session has expired. Please log in again.',
      );
    }
  }

  static String formatSqlDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Calls `get_facility_booked_slots(BIGINT, DATE)` to retrieve occupied slots.
  Future<List<BookedSlot>> fetchBookedSlots({
    required int facilityId,
    required DateTime date,
  }) async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc(
        'get_facility_booked_slots',
        params: {
          'p_facility_id': facilityId,
          'p_booking_date': formatSqlDate(date),
        },
      );

      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(BookedSlot.fromJson)
          .toList();
    } on BookingServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw BookingServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const BookingServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const BookingServiceException(
        'Unable to load time slots. Please try again.',
      );
    }
  }

  /// Calls `create_booking(BIGINT, DATE, TIME, TIME)`.
  /// Server validates ownership, working hours, overlaps, and price.
  Future<Booking> createBooking({
    required int facilityId,
    required DateTime date,
    required String startTime,
    required String endTime,
  }) async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc(
        'create_booking',
        params: {
          'p_facility_id': facilityId,
          'p_booking_date': formatSqlDate(date),
          'p_start_time': startTime,
          'p_end_time': endTime,
        },
      );

      final list = (rows as List<dynamic>).cast<Map<String, dynamic>>();
      if (list.isEmpty) {
        throw const BookingServiceException(
          'Booking could not be confirmed. Please try again.',
        );
      }

      final row = list.first;
      return Booking.fromJson(
        row,
        facilityImageUrl: FacilityService.instance.resolveImageUrl(
          row['facility_image_path'] as String?,
        ),
      );
    } on BookingServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw BookingServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const BookingServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const BookingServiceException(
        'Unable to complete booking. Please try again.',
      );
    }
  }

  /// Calls `get_my_bookings()` for the authenticated member.
  Future<List<Booking>> fetchMyBookings() async {
    _ensureAuthenticated();
    try {
      final rows = await _client.rpc('get_my_bookings');
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (row) => Booking.fromJson(
              row,
              facilityImageUrl: FacilityService.instance.resolveImageUrl(
                row['facility_image_path'] as String?,
              ),
            ),
          )
          .toList();
    } on BookingServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw BookingServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const BookingServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const BookingServiceException(
        'Unable to load your bookings. Please try again.',
      );
    }
  }

  /// Calls `cancel_my_booking(UUID)` for an eligible booking.
  Future<void> cancelBooking(String bookingId) async {
    _ensureAuthenticated();
    try {
      await _client.rpc(
        'cancel_my_booking',
        params: {'p_booking_id': bookingId},
      );
    } on BookingServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw BookingServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const BookingServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const BookingServiceException(
        'Unable to cancel this booking. Please try again.',
      );
    }
  }

  String _mapPostgrestError(PostgrestException e) {
    final msg = e.message;
    final lower = msg.toLowerCase();

    if (e.code == '23P01' || lower.contains('already booked')) {
      return 'This time slot is no longer available. Please select another slot.';
    }
    if (lower.contains('authentication required')) {
      return 'Your session has expired. Please log in again.';
    }
    if (lower.contains('facility is not available')) {
      return 'This facility is currently unavailable for booking.';
    }
    if (lower.contains('in the past')) {
      return 'Cannot book a date or time slot in the past.';
    }
    if (lower.contains('outside facility working hours')) {
      return 'Selected time is outside facility working hours.';
    }
    if (lower.contains('slot duration') || lower.contains('invalid booking start')) {
      return 'Invalid time slot selected for this facility.';
    }
    if (lower.contains('already cancelled')) {
      return 'This booking has already been cancelled.';
    }
    if (lower.contains('not authorized')) {
      return 'You are not authorized to modify this booking.';
    }
    if (lower.contains('past or ongoing') || lower.contains('only upcoming')) {
      return 'This booking is no longer eligible for cancellation.';
    }
    if (lower.contains('booking not found')) {
      return 'Booking record was not found.';
    }
    if (lower.contains('account is not active')) {
      return 'Your membership account is not active.';
    }
    if (e.code == '42501' || lower.contains('permission denied')) {
      return 'You do not have permission to perform this action.';
    }
    return 'Something went wrong with your booking. Please try again.';
  }
}
