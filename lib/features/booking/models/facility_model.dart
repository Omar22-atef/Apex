import 'package:flutter/material.dart';

class Facility {
  /// Kept as [String] (stringified BIGINT) for compatibility with
  /// [PaymentRequest] / [BookingDraft] in the Payments module.
  final String id;
  final String name;
  final String? description;
  final String imagePath;
  final String? imageUrl;

  /// PostgreSQL `TIME` string in `HH:mm:ss` format.
  final String openingTime;

  /// PostgreSQL `TIME` string in `HH:mm:ss` format.
  final String closingTime;
  final int slotDurationMinutes;
  final double price;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Facility({
    required this.id,
    required this.name,
    this.description,
    required this.imagePath,
    this.imageUrl,
    required this.openingTime,
    required this.closingTime,
    required this.slotDurationMinutes,
    required this.price,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  int get facilityId => int.parse(id);

  /// Compatibility getter used by [BookingDraft.price].
  double get pricePerHour => price;

  /// Compatibility getter used by [OrderSummaryCard] in the Payments module.
  IconData get icon => Icons.sports_tennis_outlined;

  bool get isAvailable => isActive;

  String get operatingHours =>
      '${formatSqlTime(openingTime)} – ${formatSqlTime(closingTime)}';

  String get slotDurationLabel {
    if (slotDurationMinutes == 60) return '1 hour per slot';
    if (slotDurationMinutes % 60 == 0) {
      final hours = slotDurationMinutes ~/ 60;
      return '$hours hours per slot';
    }
    return '$slotDurationMinutes min per slot';
  }

  factory Facility.fromJson(
    Map<String, dynamic> json, {
    String? imageUrl,
  }) {
    return Facility(
      id: json['id'].toString(),
      name: json['name'] as String,
      description: json['description'] as String?,
      imagePath: (json['image_path'] as String?) ?? '',
      imageUrl: imageUrl,
      openingTime: (json['opening_time'] as String?) ?? '08:00:00',
      closingTime: (json['closing_time'] as String?) ?? '22:00:00',
      slotDurationMinutes:
          (json['slot_duration_minutes'] as num?)?.toInt() ?? 60,
      price: _parseDouble(json['price']),
      isActive: (json['is_active'] as bool?) ?? true,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': facilityId,
      'name': name,
      'description': description,
      'image_path': imagePath,
      'opening_time': openingTime,
      'closing_time': closingTime,
      'slot_duration_minutes': slotDurationMinutes,
      'price': price,
      'is_active': isActive,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  /// Formats a PostgreSQL `HH:mm:ss` string into `h:mm AM/PM`.
  static String formatSqlTime(String sqlTime) {
    final parts = sqlTime.split(':');
    if (parts.length < 2) return sqlTime;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    final period = hour < 12 ? 'AM' : 'PM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $period';
  }
}
