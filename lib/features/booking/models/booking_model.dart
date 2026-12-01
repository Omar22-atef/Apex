import 'facility_model.dart';

enum BookingStatus {
  pending,
  confirmed,
  upcoming,
  completed,
  cancelled;

  static BookingStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return BookingStatus.pending;
      case 'confirmed':
        return BookingStatus.confirmed;
      case 'completed':
        return BookingStatus.completed;
      case 'cancelled':
        return BookingStatus.cancelled;
      case 'upcoming':
        return BookingStatus.upcoming;
      default:
        return BookingStatus.pending;
    }
  }

  String get label {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.upcoming:
        return 'Upcoming';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class BookedSlot {
  final String startTime;
  final String endTime;

  const BookedSlot({
    required this.startTime,
    required this.endTime,
  });

  factory BookedSlot.fromJson(Map<String, dynamic> json) {
    return BookedSlot(
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
    );
  }
}

class FacilityTimeSlot {
  final String startTime;
  final String endTime;
  final String label;
  final bool isBooked;
  final bool isPast;

  const FacilityTimeSlot({
    required this.startTime,
    required this.endTime,
    required this.label,
    required this.isBooked,
    required this.isPast,
  });

  bool get isAvailable => !isBooked && !isPast;
}

class Booking {
  final String id;
  final String? userId;
  final String facilityId;
  final String facilityName;
  final String? facilityImagePath;
  final String? facilityImageUrl;
  final DateTime bookingDate;
  final String startTime;
  final String endTime;
  BookingStatus status;
  final double price;
  final bool isCancellable;
  final DateTime? createdAt;

  // Optional compatibility overrides for legacy mock callers (PaymentController).
  final String? _legacyTimeSlot;
  final String? _legacyDuration;

  Booking({
    required this.id,
    this.userId,
    required this.facilityId,
    required this.facilityName,
    this.facilityImagePath,
    this.facilityImageUrl,
    DateTime? bookingDate,
    DateTime? date,
    this.startTime = '',
    this.endTime = '',
    String? timeSlot,
    String? duration,
    double? price,
    double? totalPrice,
    required this.status,
    this.isCancellable = false,
    this.createdAt,
  })  : bookingDate = bookingDate ?? date ?? DateTime.now(),
        price = price ?? totalPrice ?? 0.0,
        _legacyTimeSlot = timeSlot,
        _legacyDuration = duration;

  /// Compatibility getters used by [PaymentController].
  DateTime get date => bookingDate;
  double get totalPrice => price;

  String get timeSlot {
    if (_legacyTimeSlot != null && _legacyTimeSlot.isNotEmpty) {
      return _legacyTimeSlot;
    }
    if (startTime.isEmpty || endTime.isEmpty) return '-';
    return '${Facility.formatSqlTime(startTime)} – ${Facility.formatSqlTime(endTime)}';
  }

  String get duration {
    if (_legacyDuration != null && _legacyDuration.isNotEmpty) {
      return _legacyDuration;
    }
    final startMin = _toMinutes(startTime);
    final endMin = _toMinutes(endTime);
    if (startMin == null || endMin == null || endMin <= startMin) {
      return '1 slot';
    }
    final diff = endMin - startMin;
    if (diff == 60) return '1 hour';
    if (diff % 60 == 0) return '${diff ~/ 60} hours';
    return '$diff min';
  }

  String get referenceId {
    if (id.length >= 8) {
      return 'BK-${id.substring(0, 8).toUpperCase()}';
    }
    return 'BK-${id.padLeft(6, '0')}';
  }

  String get statusLabel => status.label;

  factory Booking.fromJson(
    Map<String, dynamic> json, {
    String? facilityImageUrl,
  }) {
    final parsedDate =
        DateTime.tryParse((json['booking_date'] as String?) ?? '') ??
            DateTime.now();

    return Booking(
      id: json['id'].toString(),
      userId: json['user_id']?.toString(),
      facilityId: json['facility_id'].toString(),
      facilityName: (json['facility_name'] as String?) ?? 'Facility',
      facilityImagePath: json['facility_image_path'] as String?,
      facilityImageUrl: facilityImageUrl,
      bookingDate: parsedDate,
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
      status: BookingStatus.fromString((json['status'] as String?) ?? 'pending'),
      price: _parseDouble(json['price']),
      isCancellable: (json['is_cancellable'] as bool?) ?? false,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static int? _toMinutes(String sqlTime) {
    final parts = sqlTime.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }
}

class TimeSlot {
  final String label;
  final bool isAvailable;

  const TimeSlot({required this.label, required this.isAvailable});
}
