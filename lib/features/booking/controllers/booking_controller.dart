import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/booking_model.dart';
import '../models/facility_model.dart';
import '../services/booking_service.dart';
import '../../payments/services/payment_controller.dart';

class BookingController extends ChangeNotifier {
  BookingController._();

  static final BookingController instance = BookingController._();

  final BookingService _service = BookingService.instance;

  // Slot availability state
  List<BookedSlot> _bookedSlots = [];
  bool _isLoadingSlots = false;
  String? _slotsError;
  String? _loadedFacilityId;
  DateTime? _loadedDate;

  // User bookings state
  List<Booking> _myBookings = [];
  bool _isLoadingBookings = false;
  String? _bookingsError;

  // Mutation guard
  bool _isSubmitting = false;

  List<BookedSlot> get bookedSlots => List.unmodifiable(_bookedSlots);
  bool get isLoadingSlots => _isLoadingSlots;
  String? get slotsError => _slotsError;

  List<Booking> get myBookings => List.unmodifiable(_myBookings);
  bool get isLoadingBookings => _isLoadingBookings;
  String? get bookingsError => _bookingsError;
  bool get isSubmitting => _isSubmitting;

  List<Booking> getFilteredBookings(BookingStatus? filter) {
    if (filter == null) return myBookings;
    return _myBookings.where((b) => b.status == filter).toList();
  }

  /// Fetches occupied slots from `get_facility_booked_slots(BIGINT, DATE)`.
  Future<void> loadBookedSlots({
    required Facility facility,
    required DateTime date,
  }) async {
    _isLoadingSlots = true;
    _slotsError = null;
    _loadedFacilityId = facility.id;
    _loadedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();

    try {
      _bookedSlots = await _service.fetchBookedSlots(
        facilityId: facility.facilityId,
        date: date,
      );
    } on BookingServiceException catch (e) {
      _slotsError = e.message;
      _bookedSlots = [];
    } catch (_) {
      _slotsError = 'Unable to load available slots. Please try again.';
      _bookedSlots = [];
    } finally {
      _isLoadingSlots = false;
      notifyListeners();
    }
  }

  /// Generates selectable time slots from [facility.openingTime] to
  /// [facility.closingTime] in increments of [facility.slotDurationMinutes],
  /// marking slots as unavailable if they overlap [_bookedSlots] or have
  /// already started in `Africa/Cairo`.
  List<FacilityTimeSlot> buildTimeSlots({
    required Facility facility,
    required DateTime date,
  }) {
    final openMin = _parseMinutes(facility.openingTime);
    final closeMin = _parseMinutes(facility.closingTime);
    final duration = facility.slotDurationMinutes;
    if (openMin == null || closeMin == null || duration <= 0) {
      return const [];
    }

    // Approximate Africa/Cairo wall-clock for UI slot disabling;
    // the database remains authoritative on Africa/Cairo time validation.
    final cairoNow = DateTime.now().toUtc().add(const Duration(hours: 2));
    final cairoToday = DateTime(cairoNow.year, cairoNow.month, cairoNow.day);
    final selectedDay = DateTime(date.year, date.month, date.day);
    final nowMinutes = cairoNow.hour * 60 + cairoNow.minute;

    final slots = <FacilityTimeSlot>[];
    for (var start = openMin; start + duration <= closeMin; start += duration) {
      final end = start + duration;
      final startSql = _minutesToSqlTime(start);
      final endSql = _minutesToSqlTime(end);

      final isPast = selectedDay.isBefore(cairoToday) ||
          (selectedDay == cairoToday && start <= nowMinutes);

      final isBooked = _bookedSlots.any((booked) {
        final bStart = _parseMinutes(booked.startTime);
        final bEnd = _parseMinutes(booked.endTime);
        if (bStart == null || bEnd == null) return false;
        return start < bEnd && end > bStart;
      });

      slots.add(
        FacilityTimeSlot(
          startTime: startSql,
          endTime: endSql,
          label:
              '${Facility.formatSqlTime(startSql)} – ${Facility.formatSqlTime(endSql)}',
          isBooked: isBooked,
          isPast: isPast,
        ),
      );
    }
    return slots;
  }

  /// Creates a booking via `create_booking` RPC.
  /// Prepared for Payment integration handoff; guards against duplicate taps.
  Future<({Booking? booking, String? error})> createBooking({
    required Facility facility,
    required DateTime date,
    required String startTime,
    required String endTime,
  }) async {
    if (_isSubmitting) {
      return (
        booking: null,
        error: 'A booking request is already in progress.',
      );
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final booking = await _service.createBooking(
        facilityId: facility.facilityId,
        date: date,
        startTime: startTime,
        endTime: endTime,
      );

      // Refresh slot availability and user's bookings list.
      await Future.wait([
        loadBookedSlots(facility: facility, date: date),
        loadMyBookings(),
      ]);

      return (booking: booking, error: null);
    } on BookingServiceException catch (e) {
      return (booking: null, error: e.message);
    } catch (_) {
      return (
        booking: null,
        error: 'Unable to create booking. Please try again.',
      );
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Fetches the authenticated user's bookings via `get_my_bookings()`.
  Future<void> loadMyBookings() async {
    if (_isLoadingBookings) return;
    _isLoadingBookings = true;
    _bookingsError = null;
    notifyListeners();

    try {
      _myBookings = await _service.fetchMyBookings();
    } on BookingServiceException catch (e) {
      _bookingsError = e.message;
    } catch (_) {
      _bookingsError = 'Unable to load your bookings. Please try again.';
    } finally {
      _isLoadingBookings = false;
      notifyListeners();
    }
  }

  /// Cancels an eligible booking via `cancel_my_booking(UUID)`.
  /// Returns `null` on success, or a user-friendly error message.
  Future<String?> cancelBooking(Booking booking) async {
    if (_isSubmitting) {
      return 'Please wait for the current action to finish.';
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      await _service.cancelBooking(booking.id);
      // Payments module: return the money in Stripe if this booking was paid
      // (the database already marks the payment as refunded).
      unawaited(PaymentController.instance.refundBookingIfPaid(booking.id));
      await loadMyBookings();

      // Refresh occupied slots if the user currently has the same facility/date open.
      final bookingDay = DateTime(
        booking.bookingDate.year,
        booking.bookingDate.month,
        booking.bookingDate.day,
      );
      if (_loadedFacilityId == booking.facilityId &&
          _loadedDate == bookingDay) {
        _bookedSlots = await _service.fetchBookedSlots(
          facilityId: int.parse(booking.facilityId),
          date: booking.bookingDate,
        );
      }
      return null;
    } on BookingServiceException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to cancel this booking. Please try again.';
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearSessionState() {
    _bookedSlots = [];
    _myBookings = [];
    _slotsError = null;
    _bookingsError = null;
    _loadedFacilityId = null;
    _loadedDate = null;
    notifyListeners();
  }

  static int? _parseMinutes(String sqlTime) {
    final parts = sqlTime.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  static String _minutesToSqlTime(int totalMinutes) {
    final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final m = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m:00';
  }
}
