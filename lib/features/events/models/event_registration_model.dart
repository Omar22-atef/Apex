import '../../booking/models/facility_model.dart';

enum RegistrationStatus {
  registered,
  attended,
  cancelled;

  static RegistrationStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'registered':
        return RegistrationStatus.registered;
      case 'attended':
        return RegistrationStatus.attended;
      case 'cancelled':
        return RegistrationStatus.cancelled;
      default:
        return RegistrationStatus.registered;
    }
  }

  String get label {
    switch (this) {
      case RegistrationStatus.registered:
        return 'Registered';
      case RegistrationStatus.attended:
        return 'Attended';
      case RegistrationStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class EventRegistration {
  final String id;
  final int eventId;
  final String userId;
  final DateTime registrationDate;
  final RegistrationStatus status;
  final String eventTitle;
  final String? eventDescription;
  final String eventImagePath;
  final String? eventImageUrl;
  final DateTime eventDate;
  final String startTime;
  final String endTime;
  final String eventStatus;
  final int facilityId;
  final String facilityName;
  final bool hasStarted;
  final bool isCancellable;

  const EventRegistration({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.registrationDate,
    required this.status,
    required this.eventTitle,
    this.eventDescription,
    required this.eventImagePath,
    this.eventImageUrl,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.eventStatus,
    required this.facilityId,
    required this.facilityName,
    required this.hasStarted,
    required this.isCancellable,
  });

  String get referenceId {
    if (id.length >= 8) {
      return 'EV-${id.substring(0, 8).toUpperCase()}';
    }
    return 'EV-$id';
  }

  String get formattedTime =>
      '${Facility.formatSqlTime(startTime)} – ${Facility.formatSqlTime(endTime)}';

  String get statusLabel => status.label;

  factory EventRegistration.fromJson(
    Map<String, dynamic> json, {
    String? eventImageUrl,
  }) {
    return EventRegistration(
      id: json['id'].toString(),
      eventId: (json['event_id'] as num).toInt(),
      userId: json['user_id'].toString(),
      registrationDate:
          DateTime.tryParse((json['registration_date'] as String?) ?? '') ??
              DateTime.now(),
      status: RegistrationStatus.fromString(
        (json['status'] as String?) ?? 'registered',
      ),
      eventTitle: (json['event_title'] as String?) ?? '',
      eventDescription: json['event_description'] as String?,
      eventImagePath: (json['event_image_path'] as String?) ?? '',
      eventImageUrl: eventImageUrl,
      eventDate: DateTime.tryParse((json['event_date'] as String?) ?? '') ??
          DateTime.now(),
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
      eventStatus: (json['event_status'] as String?) ?? 'published',
      facilityId: (json['facility_id'] as num?)?.toInt() ?? 0,
      facilityName: (json['facility_name'] as String?) ?? 'Club Facility',
      hasStarted: (json['has_started'] as bool?) ?? false,
      isCancellable: (json['is_cancellable'] as bool?) ?? false,
    );
  }
}
