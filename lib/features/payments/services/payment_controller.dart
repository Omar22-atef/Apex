import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../booking/controllers/booking_controller.dart';
import '../../booking/models/booking_model.dart';
import '../../notifications/services/notification_controller.dart';
import '../../subscriptions/services/membership_controller.dart';
import '../models/payment_model.dart';
import '../models/payment_request_model.dart';
import 'payment_service.dart';
import 'stripe_checkout.dart';

enum PaymentOutcome { success, cancelled, failed }

/// Result returned to the Payment screen.
class PaymentResult {
  const PaymentResult._(this.outcome, {this.payment, this.message});

  const PaymentResult.success(Payment payment)
      : this._(PaymentOutcome.success, payment: payment);
  const PaymentResult.cancelled()
      : this._(PaymentOutcome.cancelled, message: 'Payment cancelled.');
  const PaymentResult.failure(String message)
      : this._(PaymentOutcome.failed, message: message);

  final PaymentOutcome outcome;
  final Payment? payment;
  final String? message;

  bool get isSuccess => outcome == PaymentOutcome.success && payment != null;
}

/// Checkout + payment history.
///
/// Checkout flow:
///   1. (booking only) create the booking as `pending` -> holds the slot
///   2. Edge Function `create-payment-intent` (price read from database)
///   3. Stripe PaymentSheet (member enters the card)
///   4. Edge Function `finalize-payment` -> subscription / booking confirmed,
///      payment + receipt + notification saved by the database
///   If the member cancels or the card fails, the pending booking is
///   cancelled so the slot becomes free again.
class PaymentController extends ChangeNotifier {
  PaymentController._() {
    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) clear();
    });
  }

  static final PaymentController instance = PaymentController._();

  final PaymentService _service = PaymentService.instance;
  // ignore: unused_field
  late final StreamSubscription<AuthState> _authSubscription;

  List<Payment> _payments = [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isProcessing = false;
  String? _error;

  List<Payment> get payments => List.unmodifiable(_payments);
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isProcessing => _isProcessing;
  String? get error => _error;

  double get totalPaid => _payments
      .where((p) => p.status == PaymentStatus.paid)
      .fold(0.0, (sum, p) => sum + p.amount);

  Payment? findById(String id) {
    for (final payment in _payments) {
      if (payment.id == id) return payment;
    }
    return null;
  }

  Future<void> load({bool force = true}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final memberName = MembershipController.instance.membership?.memberName;
      _payments = (await _service.fetchMyPayments())
          .map((p) => memberName == null ? p : p.copyWith(payerName: memberName))
          .toList();
      _hasLoaded = true;
    } on PaymentServiceException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to load your payments.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clear() {
    _payments = [];
    _hasLoaded = false;
    _error = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Checkout
  // ---------------------------------------------------------------------------

  Future<PaymentResult> checkout(PaymentRequest request) async {
    if (_isProcessing) {
      return const PaymentResult.failure(
        'A payment is already being processed.',
      );
    }

    _isProcessing = true;
    notifyListeners();

    Booking? pendingBooking;
    var charged = false;

    try {
      // 1. Booking: create it first so the slot is held while paying.
      final draft = request.booking;
      if (draft != null) {
        final created = await BookingController.instance.createBooking(
          facility: draft.facility,
          date: draft.date,
          startTime: draft.slot.startTime,
          endTime: draft.slot.endTime,
        );
        if (created.booking == null) {
          return PaymentResult.failure(
            created.error ?? 'Unable to reserve this slot.',
          );
        }
        pendingBooking = created.booking;
      }

      // 2. PaymentIntent (the server decides the amount).
      final intent = await _service.createPaymentIntent(
        planId: request.plan?.id,
        bookingId: pendingBooking?.id,
      );

      // 3. Stripe PaymentSheet.
      final sheet = await StripeCheckout.present(
        clientSecret: intent.clientSecret,
        customerName: MembershipController.instance.membership?.memberName,
      );
      if (sheet.status == StripeCheckoutStatus.canceled) {
        await _releaseBooking(pendingBooking);
        return const PaymentResult.cancelled();
      }
      if (sheet.status == StripeCheckoutStatus.failed) {
        await _releaseBooking(pendingBooking);
        return PaymentResult.failure(sheet.message ?? 'Payment failed.');
      }
      charged = true;

      // 4. Record it (subscription / booking confirmed by the database).
      final paymentId = await _service.finalizePayment(intent.paymentIntentId);

      await Future.wait([
        load(),
        MembershipController.instance.refresh(),
        NotificationController.instance.load(),
        if (draft != null) BookingController.instance.loadMyBookings(),
      ]);

      final payment = findById(paymentId);
      if (payment == null) {
        return const PaymentResult.failure(
          'Payment received. It will appear in Payment History shortly.',
        );
      }
      return PaymentResult.success(payment);
    } on PaymentServiceException catch (e) {
      // Never cancel the booking after the card was charged:
      // the webhook will still confirm it.
      if (!charged) await _releaseBooking(pendingBooking);
      return PaymentResult.failure(e.message);
    } catch (_) {
      if (!charged) await _releaseBooking(pendingBooking);
      return const PaymentResult.failure('Payment failed. Please try again.');
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Called after a booking is cancelled: returns the money in Stripe.
  /// The database already marked the payment as refunded (trigger).
  Future<void> refundBookingIfPaid(String bookingId) async {
    try {
      await _service.refundBookingPayment(bookingId);
    } catch (e) {
      debugPrint('Refund request failed: $e');
    }
    await Future.wait([load(), NotificationController.instance.load()]);
  }

  Future<void> _releaseBooking(Booking? booking) async {
    if (booking == null) return;
    try {
      await BookingController.instance.cancelBooking(booking);
    } catch (e) {
      debugPrint('Could not release pending booking: $e');
    }
  }
}
