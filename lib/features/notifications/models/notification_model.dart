import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';

enum NotificationType {
  payment(Icons.receipt_long_outlined),
  membership(Icons.card_membership_outlined),
  booking(Icons.event_available_outlined),
  event(Icons.celebration_outlined),
  general(Icons.notifications_outlined);

  const NotificationType(this.icon);
  final IconData icon;

  /// The `notifications` table has no type column, so the type is worked
  /// out from the title.
  static NotificationType fromTitle(String title) {
    final t = title.toLowerCase();
    if (t.contains('membership')) return NotificationType.membership;
    if (t.contains('booking')) return NotificationType.booking;
    if (t.contains('payment') || t.contains('refund')) {
      return NotificationType.payment;
    }
    if (t.contains('event')) return NotificationType.event;
    return NotificationType.general;
  }
}

/// A row of `public.notifications`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  NotificationType get type => NotificationType.fromTitle(title);

  /// Screen opened when the notification is tapped.
  String? get route {
    final t = title.toLowerCase();
    if (t.contains('expiring')) return AppRoutes.renewal;
    switch (type) {
      case NotificationType.membership:
        return AppRoutes.subscriptionDetails;
      case NotificationType.booking:
        return AppRoutes.myBookings;
      case NotificationType.payment:
        return AppRoutes.paymentHistory;
      case NotificationType.event:
        return AppRoutes.myEvents;
      case NotificationType.general:
        return null;
    }
  }

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'].toString(),
      title: (json['title'] as String?) ?? 'Notification',
      body: (json['message'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '')
              ?.toLocal() ??
          DateTime.now(),
      isRead: (json['is_read'] as bool?) ?? false,
    );
  }
}
