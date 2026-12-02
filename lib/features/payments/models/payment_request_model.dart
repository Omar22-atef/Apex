import '../../../core/utils/app_formatters.dart';
import '../../booking/models/booking_model.dart';
import '../../booking/models/facility_model.dart';
import '../../subscriptions/models/membership_plan_model.dart';
import '../../subscriptions/models/subscription_model.dart';
import 'payment_model.dart';

/// A facility slot the member picked but has not paid for yet.
/// The booking row is created (as `pending`) only when they press "Pay".
class BookingDraft {
  const BookingDraft({
    required this.facility,
    required this.date,
    required this.slot,
  });

  final Facility facility;
  final DateTime date;
  final FacilityTimeSlot slot;

  String get timeSlot => slot.label;

  /// One slot = facility.price (the database calculates the same).
  double get price => facility.price;
}

/// Everything the Payment screen needs to charge the member.
/// Passed as the route argument of [AppRoutes.payment].
class PaymentRequest {
  const PaymentRequest._({
    required this.purpose,
    required this.itemName,
    required this.description,
    required this.amount,
    required this.details,
    this.plan,
    this.booking,
  });

  factory PaymentRequest.membership({
    required MembershipPlan plan,
    required SubscriptionAction action,
    required DateTime startDate,
    required DateTime newExpiry,
  }) {
    return PaymentRequest._(
      purpose: action == SubscriptionAction.renewal
          ? PaymentPurpose.renewal
          : PaymentPurpose.membership,
      itemName: '${plan.name} Membership',
      description: action.label,
      amount: plan.price,
      plan: plan,
      details: {
        'Plan': plan.name,
        'Duration': plan.durationLabel,
        'Type': action.label,
        'Starts': AppFormatters.date(startDate),
        'Valid until': AppFormatters.date(newExpiry),
      },
    );
  }

  factory PaymentRequest.booking(BookingDraft draft) {
    return PaymentRequest._(
      purpose: PaymentPurpose.booking,
      itemName: draft.facility.name,
      description: 'Facility Booking',
      amount: draft.price,
      booking: draft,
      details: {
        'Facility': draft.facility.name,
        'Date': AppFormatters.date(draft.date),
        'Time': draft.timeSlot,
        'Duration': '${draft.facility.slotDurationMinutes} min',
      },
    );
  }

  final PaymentPurpose purpose;
  final String itemName;
  final String description;
  final double amount;

  /// Ordered label/value pairs shown in the order summary.
  final Map<String, String> details;

  final MembershipPlan? plan;
  final BookingDraft? booking;

  bool get isBooking => booking != null;
}
