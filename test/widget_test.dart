import 'package:flutter_test/flutter_test.dart';

import 'package:final_project_mobile_application/core/utils/app_date_utils.dart';
import 'package:final_project_mobile_application/features/notifications/models/notification_model.dart';
import 'package:final_project_mobile_application/features/payments/models/payment_model.dart';
import 'package:final_project_mobile_application/features/subscriptions/models/membership_plan_model.dart';
import 'package:final_project_mobile_application/features/subscriptions/models/subscription_model.dart';

/// Pure model tests (no Supabase / network needed).
void main() {
  String sqlDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  final monthly = MembershipPlan.fromJson({
    'id': 1,
    'plan_name': 'Monthly',
    'price': 49,
    'duration_days': 30,
    'max_guests_per_month': 1,
    'is_active': true,
  });
  final quarterly = MembershipPlan.fromJson({
    'id': 2,
    'plan_name': 'Quarterly',
    'price': '129.00',
    'duration_days': 90,
    'max_guests_per_month': 2,
  });

  group('MembershipPlan', () {
    test('parses a membership_plans row', () {
      expect(quarterly.id, 2);
      expect(quarterly.price, 129);
      expect(quarterly.durationLabel, '3 Months');
      expect(quarterly.isPopular, isTrue);
      expect(quarterly.features.first, '2 guest passes per month');
    });

    test('calculates savings against the monthly plan', () {
      expect(quarterly.savingsComparedTo(monthly), 18); // 49 * 3 - 129
      expect(monthly.savingsComparedTo(monthly), 0);
    });
  });

  group('Membership.fromHistory', () {
    test('expiry includes an already-paid renewal', () {
      final today = AppDateUtils.today();
      DateTime day(int offset) =>
          DateTime(today.year, today.month, today.day + offset);
      final currentStart = day(-10);
      final currentEnd = day(5);
      final renewalStart = day(6);
      final renewalEnd = day(35);

      final history = [
        SubscriptionRecord.fromJson({
          'id': 'b',
          'plan_id': 1,
          'start_date': sqlDate(renewalStart),
          'end_date': sqlDate(renewalEnd),
          'previous_subscription_id': 'a',
          'membership_plans': {
            'id': 1,
            'plan_name': 'Monthly',
            'price': 49,
            'duration_days': 30,
          },
        }),
        SubscriptionRecord.fromJson({
          'id': 'a',
          'plan_id': 2,
          'start_date': sqlDate(currentStart),
          'end_date': sqlDate(currentEnd),
          'membership_plans': {
            'id': 2,
            'plan_name': 'Quarterly',
            'price': 129,
            'duration_days': 90,
          },
        }),
      ];

      final membership =
          Membership.fromHistory(history, memberName: 'Test Member')!;
      expect(membership.plan.name, 'Quarterly'); // the period covering today
      expect(membership.expiryDate, renewalEnd);
      expect(membership.status, MembershipStatus.active);
      expect(membership.memberSince, currentStart);
    });

    test('no history means no membership', () {
      expect(Membership.fromHistory(const [], memberName: 'X'), isNull);
    });
  });

  group('Payment.fromJson', () {
    test('booking payment', () {
      final payment = Payment.fromJson({
        'id': 'p1',
        'receipt_number': 'RCPT-2026-001001',
        'transaction_reference': 'pi_123',
        'purpose': 'booking',
        'amount': '100.00',
        'status': 'paid',
        'created_at': '2026-12-02T10:00:00Z',
        'booking_id': 'abcdef12-3456',
        'bookings': {
          'booking_date': '2026-12-05',
          'start_time': '14:00:00',
          'facilities': {'name': 'Badminton Court'},
        },
      });
      expect(payment.purpose, PaymentPurpose.booking);
      expect(payment.itemName, 'Badminton Court');
      expect(payment.amount, 100);
      expect(payment.status, PaymentStatus.paid);
      expect(payment.referenceId, 'BK-ABCDEF12');
      expect(payment.hasReceipt, isTrue);
    });

    test('renewal payment', () {
      final payment = Payment.fromJson({
        'id': 'p2',
        'purpose': 'subscription',
        'amount': 49,
        'status': 'refunded',
        'subscription_id': '11112222-x',
        'subscriptions': {
          'start_date': '2026-12-01',
          'end_date': '2026-12-30',
          'previous_subscription_id': 'old',
          'membership_plans': {'plan_name': 'Monthly'},
        },
      });
      expect(payment.purpose, PaymentPurpose.renewal);
      expect(payment.itemName, 'Monthly Membership');
      expect(payment.status, PaymentStatus.refunded);
    });
  });

  test('notification type and route come from the title', () {
    expect(
      NotificationType.fromTitle('Membership renewed'),
      NotificationType.membership,
    );
    expect(
      NotificationType.fromTitle('Payment refunded'),
      NotificationType.payment,
    );
    expect(
      NotificationType.fromTitle('Booking confirmed'),
      NotificationType.booking,
    );
  });

  test('AppDateUtils.daysBetween ignores daylight saving', () {
    expect(
      AppDateUtils.daysBetween(DateTime(2026, 4, 20), DateTime(2026, 5, 10)),
      20,
    );
  });
}
