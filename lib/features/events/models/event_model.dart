import '../../booking/models/facility_model.dart';

class ClubEvent {
  final int id;
  final String title;
  final String? description;
  final String imagePath;
  final String? imageUrl;
  final DateTime eventDate;
  final String startTime;
  final String endTime;
  final int capacity;
  final int facilityId;
  final String facilityName;
  final String status;
  final int registeredCount;
  final int remainingSeats;
  final bool hasStarted;
  final bool isRegistered;
  final String? myRegistrationId;
  final String? myRegistrationStatus;

  const ClubEvent({
    required this.id,
    required this.title,
    this.description,
    required this.imagePath,
    this.imageUrl,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.capacity,
    required this.facilityId,
    required this.facilityName,
    required this.status,
    required this.registeredCount,
    required this.remainingSeats,
    required this.hasStarted,
    required this.isRegistered,
    this.myRegistrationId,
    this.myRegistrationStatus,
  });

  bool get isFull => remainingSeats <= 0;

  String get formattedTime =>
      '${Facility.formatSqlTime(startTime)} – ${Facility.formatSqlTime(endTime)}';

  String get statusLabel {
    if (status.isEmpty) return 'Published';
    return status[0].toUpperCase() + status.substring(1);
  }

  factory ClubEvent.fromJson(
    Map<String, dynamic> json, {
    String? imageUrl,
  }) {
    return ClubEvent(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      imagePath: (json['image_path'] as String?) ?? '',
      imageUrl: imageUrl,
      eventDate: DateTime.tryParse((json['event_date'] as String?) ?? '') ??
          DateTime.now(),
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      facilityId: (json['facility_id'] as num?)?.toInt() ?? 0,
      facilityName: (json['facility_name'] as String?) ?? 'Club Facility',
      status: (json['status'] as String?) ?? 'published',
      registeredCount: (json['registered_count'] as num?)?.toInt() ?? 0,
      remainingSeats: (json['remaining_seats'] as num?)?.toInt() ?? 0,
      hasStarted: (json['has_started'] as bool?) ?? false,
      isRegistered: (json['is_registered'] as bool?) ?? false,
      myRegistrationId: json['my_registration_id']?.toString(),
      myRegistrationStatus: json['my_registration_status'] as String?,
    );
  }
}
