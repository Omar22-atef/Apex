import '../../../core/utils/app_formatters.dart';

/// What the payment was for.
enum PaymentPurpose {
  membership('Membership'),
  renewal('Renewal'),
  booking('Booking');

  const PaymentPurpose(this.label);
  final String label;

  bool get isMembership => this != PaymentPurpose.booking;
}

/// Matches the CHECK constraint on `payments.status`.
enum PaymentStatus {
  pending('Pending'),
  paid('Paid'),
  failed('Failed'),
  cancelled('Cancelled'),
  refunded('Refunded');

  const PaymentStatus(this.label);
  final String label;

  static PaymentStatus fromString(String? value) {
    for (final status in PaymentStatus.values) {
      if (status.name == value) return status;
    }
    return PaymentStatus.pending;
  }
}

/// A row of `public.payments` (with its subscription or booking).
/// Also used as the receipt.
class Payment {
  const Payment({
    required this.id,
    required this.receiptNumber,
    required this.transactionReference,
    required this.purpose,
    required this.itemName,
    required this.description,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.subscriptionId,
    this.bookingId,
    this.payerName,
  });

  final String id;
  final String receiptNumber;

  /// Stripe PaymentIntent id (pi_...).
  final String transactionReference;
  final PaymentPurpose purpose;
  final String itemName;
  final String description;
  final double amount;
  final PaymentStatus status;
  final DateTime createdAt;
  final String? subscriptionId;
  final String? bookingId;
  final String? payerName;

  String get transactionId => transactionReference;

  /// Card details stay in Stripe; the app never sees the card number.
  String get methodLabel => 'Card • Stripe';

  bool get hasReceipt =>
      status == PaymentStatus.paid || status == PaymentStatus.refunded;

  /// BK-XXXXXXXX (same as Booking.referenceId) or SUB-XXXXXXXX.
  String? get referenceId {
    String short(String id) =>
        (id.length >= 8 ? id.substring(0, 8) : id).toUpperCase();
    if (bookingId != null) return 'BK-${short(bookingId!)}';
    if (subscriptionId != null) return 'SUB-${short(subscriptionId!)}';
    return null;
  }

  Payment copyWith({String? payerName}) {
    return Payment(
      id: id,
      receiptNumber: receiptNumber,
      transactionReference: transactionReference,
      purpose: purpose,
      itemName: itemName,
      description: description,
      amount: amount,
      status: status,
      createdAt: createdAt,
      subscriptionId: subscriptionId,
      bookingId: bookingId,
      payerName: payerName ?? this.payerName,
    );
  }

  /// Plain-text receipt (used by "Copy Receipt").
  String toReceiptText() {
    final lines = <String>[
      'SMART CLUB — PAYMENT RECEIPT',
      '----------------------------------',
      'Receipt No:   $receiptNumber',
      'Transaction:  $transactionReference',
      'Date:         ${AppFormatters.dateTime(createdAt)}',
      'Paid for:     $itemName',
      'Details:      $description',
      if (referenceId != null) 'Reference:    $referenceId',
      'Method:       $methodLabel',
      if (payerName != null) 'Payer:        $payerName',
      'Status:       ${status.label}',
      '----------------------------------',
      'TOTAL:        ${AppFormatters.currency(amount)}',
    ];
    return lines.join('\n');
  }

  /// Expects the select used by PaymentService.fetchMyPayments().
  factory Payment.fromJson(Map<String, dynamic> json) {
    final subscription = json['subscriptions'] as Map<String, dynamic>?;
    final booking = json['bookings'] as Map<String, dynamic>?;
    final isBooking = json['purpose'] == 'booking';

    String itemName;
    String description;
    PaymentPurpose purpose;

    if (isBooking) {
      final facility = booking?['facilities'] as Map<String, dynamic>?;
      itemName = (facility?['name'] as String?) ?? 'Facility Booking';
      final date = DateTime.tryParse((booking?['booking_date'] as String?) ?? '');
      final start = _formatTime(booking?['start_time'] as String?);
      description = date == null
          ? 'Facility Booking'
          : 'Facility Booking • ${AppFormatters.date(date)}'
              '${start == null ? '' : ' • $start'}';
      purpose = PaymentPurpose.booking;
    } else {
      final plan = subscription?['membership_plans'] as Map<String, dynamic>?;
      itemName = '${(plan?['plan_name'] as String?) ?? 'Club'} Membership';
      final isRenewal = subscription?['previous_subscription_id'] != null;
      final start = DateTime.tryParse((subscription?['start_date'] as String?) ?? '');
      final end = DateTime.tryParse((subscription?['end_date'] as String?) ?? '');
      final period = (start != null && end != null)
          ? ' • ${AppFormatters.date(start)} – ${AppFormatters.date(end)}'
          : '';
      description = '${isRenewal ? 'Renewal' : 'New Subscription'}$period';
      purpose = isRenewal ? PaymentPurpose.renewal : PaymentPurpose.membership;
    }

    final rawAmount = json['amount'];
    return Payment(
      id: json['id'].toString(),
      receiptNumber: (json['receipt_number'] as String?) ?? '-',
      transactionReference: (json['transaction_reference'] as String?) ?? '-',
      purpose: purpose,
      itemName: itemName,
      description: description,
      amount: rawAmount is num
          ? rawAmount.toDouble()
          : double.tryParse('$rawAmount') ?? 0,
      status: PaymentStatus.fromString(json['status'] as String?),
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '')
              ?.toLocal() ??
          DateTime.now(),
      subscriptionId: json['subscription_id'] as String?,
      bookingId: json['booking_id'] as String?,
    );
  }

  /// "14:00:00" -> "02:00 PM"
  static String? _formatTime(String? sqlTime) {
    if (sqlTime == null) return null;
    final parts = sqlTime.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return AppFormatters.time(DateTime(2000, 1, 1, h, m));
  }
}
