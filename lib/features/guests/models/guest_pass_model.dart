import 'package:flutter/material.dart';

enum GuestAccessSource { facility, event }

class GuestPrivilegeOption {
  const GuestPrivilegeOption({
    required this.source,
    required this.sourceId,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.isEnabled = false,
  });

  final GuestAccessSource source;
  final int sourceId;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isEnabled;

  String get id => '${source.name}:$sourceId';

  String get storageValue => '${source.name}|$sourceId|$title';

  GuestPrivilegeOption copyWith({bool? isEnabled}) {
    return GuestPrivilegeOption(
      source: source,
      sourceId: sourceId,
      title: title,
      subtitle: subtitle,
      icon: icon,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

enum GuestPassStatus { active, inactive }

class GuestPassRecord {
  const GuestPassRecord({
    required this.id,
    required this.initials,
    required this.guestName,
    required this.email,
    required this.phoneNumber,
    required this.visitDate,
    required this.subtitle,
    required this.status,
    required this.passCode,
    required this.qrToken,
    required this.createdAt,
    required this.expiresAt,
    this.clearedZones = const [],
    this.sponsorName = 'Alex Vance',
    this.sponsorId = '#SC-88294',
  });

  final String id;
  final String initials;
  final String guestName;
  final String email;
  final String phoneNumber;
  final String visitDate;
  final String subtitle;

  final GuestPassStatus status;

  // Human-readable invitation code. This is NOT the QR token.
  final String passCode;

  // The actual UUID stored in guest_invitations.qr_token.
  final String qrToken;

  final List<String> clearedZones;

  final String sponsorName;
  final String sponsorId;

  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isExpired => !DateTime.now().isBefore(expiresAt);

  bool get isUsable => status == GuestPassStatus.active && !isExpired;

  factory GuestPassRecord.fromMap(Map<String, dynamic> map) {
    final guestName = map['guest_name'] as String;
    final visitDate = DateTime.parse(map['visit_date'] as String);

    final createdAt = DateTime.parse(map['created_at'] as String).toLocal();

    final expiresAt = DateTime.parse(map['expires_at'] as String).toLocal();

    final invitationCode = map['invitation_code'] as String;
    final qrToken = map['qr_token'] as String;

    final rawZones = map['cleared_zones'] as List<dynamic>? ?? [];

    final clearedZones = rawZones
        .map((zone) => _formatStoredZone(zone.toString()))
        .toList();

    final rawStatus = map['status'] as String;

    final status = switch (rawStatus) {
      'active' => GuestPassStatus.active,
      'inactive' => GuestPassStatus.inactive,
      _ => throw FormatException('Unknown guest invitation status: $rawStatus'),
    };

    final formattedVisitDate = _formatReadableDate(visitDate);

    final zoneSummary = clearedZones.isEmpty
        ? 'No Access Areas'
        : '${clearedZones.length} Access Areas';

    return GuestPassRecord(
      id: map['id'] as String,
      initials: extractInitials(guestName),
      guestName: guestName,
      email: map['guest_email'] as String? ?? '',
      phoneNumber: map['guest_phone'] as String,
      visitDate: formattedVisitDate,
      subtitle: 'Valid $formattedVisitDate • $zoneSummary',
      status: status,
      passCode: '#$invitationCode',
      qrToken: qrToken,
      clearedZones: clearedZones,
      createdAt: createdAt,
      expiresAt: expiresAt,
    );
  }

  static String _formatReadableDate(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${weekdays[date.weekday - 1]}, '
        '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  static String extractInitials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'GP';

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static String _formatStoredZone(String value) {
    final parts = value.split('|');

    if (parts.length >= 3) {
      final source = parts[0];
      final name = parts.skip(2).join('|');

      if (source == 'facility') {
        return 'Facility • $name';
      }

      if (source == 'event') {
        return 'Event • $name';
      }
    }

    // Supports older invitations that stored plain text values.
    return value;
  }
}
