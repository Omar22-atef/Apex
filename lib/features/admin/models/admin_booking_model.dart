/// A booking row for the admin screens (bookings + member + facility names).
class AdminBooking {
  const AdminBooking({
    required this.id,
    required this.userId,
    required this.facilityId,
    required this.bookingDate,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.price,
    this.memberName,
    this.facilityName,
    this.createdAt,
  });

  final String id;
  final String userId;
  final int facilityId;
  final DateTime bookingDate;

  /// 'HH:mm:ss' as stored in Postgres TIME.
  final String startTime;
  final String endTime;

  /// 'pending' | 'confirmed' | 'cancelled' | 'completed'
  final String status;
  final double price;
  final String? memberName;
  final String? facilityName;
  final DateTime? createdAt;

  String get timeRange => '${_hm(startTime)} - ${_hm(endTime)}';

  static String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

  /// Expects a bookings row, optionally with embedded
  /// `profiles(full_name)` and `facilities(name)`.
  factory AdminBooking.fromMap(Map<String, dynamic> m) {
    final profile = m['profiles'];
    final facility = m['facilities'];
    return AdminBooking(
      id: m['id'] as String,
      userId: m['user_id'] as String,
      facilityId: (m['facility_id'] as num).toInt(),
      bookingDate: DateTime.parse('${m['booking_date']}'),
      startTime: '${m['start_time']}',
      endTime: '${m['end_time']}',
      status: (m['status'] as String?) ?? 'pending',
      price: (m['price'] as num?)?.toDouble() ?? 0,
      memberName: profile is Map ? profile['full_name'] as String? : null,
      facilityName: facility is Map ? facility['name'] as String? : null,
      createdAt: DateTime.tryParse('${m['created_at']}'),
    );
  }
}