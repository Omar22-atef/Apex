import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/payment_model.dart';

class PaymentServiceException implements Exception {
  const PaymentServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Response of the `create-payment-intent` Edge Function.
class PaymentIntentInfo {
  const PaymentIntentInfo({
    required this.paymentIntentId,
    required this.clientSecret,
    required this.amount,
  });

  final String paymentIntentId;
  final String clientSecret;
  final double amount;
}

/// Talks to the Stripe Edge Functions and reads the `payments` table.
class PaymentService {
  PaymentService._();

  static final PaymentService instance = PaymentService._();

  SupabaseClient get _client => Supabase.instance.client;

  static const String _paymentsSelect =
      '*, '
      'subscriptions(start_date, end_date, previous_subscription_id, '
      'membership_plans(plan_name)), '
      'bookings(booking_date, start_time, end_time, facilities(name))';

  void _ensureAuthenticated() {
    if (_client.auth.currentUser == null) {
      throw const PaymentServiceException(
        'Your session has expired. Please log in again.',
      );
    }
  }

  /// Payment history of the logged-in member, newest first.
  Future<List<Payment>> fetchMyPayments() async {
    _ensureAuthenticated();
    try {
      final rows = await _client
          .from('payments')
          .select(_paymentsSelect)
          .eq('user_id', _client.auth.currentUser!.id)
          .order('created_at', ascending: false);
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(Payment.fromJson)
          .toList();
    } on SocketException {
      throw const PaymentServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const PaymentServiceException(
        'Unable to load your payments. Please try again.',
      );
    }
  }

  /// Step 1: ask the server to create a Stripe PaymentIntent.
  /// The server reads the price from the database.
  Future<PaymentIntentInfo> createPaymentIntent({
    int? planId,
    String? bookingId,
  }) async {
    final data = await _invoke('create-payment-intent', {
      if (planId != null) ...{'purpose': 'subscription', 'plan_id': planId},
      if (bookingId != null) ...{'purpose': 'booking', 'booking_id': bookingId},
    });

    final clientSecret = data['client_secret'] as String?;
    final paymentIntentId = data['payment_intent_id'] as String?;
    if (clientSecret == null || paymentIntentId == null) {
      throw const PaymentServiceException(
        'Unable to start the payment. Please try again.',
      );
    }
    return PaymentIntentInfo(
      paymentIntentId: paymentIntentId,
      clientSecret: clientSecret,
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Step 3 (after the PaymentSheet succeeded): record the payment.
  /// Retries while Stripe still reports the payment as "processing".
  /// Returns the new payment id.
  Future<String> finalizePayment(String paymentIntentId) async {
    for (var attempt = 0; attempt < 4; attempt++) {
      final data = await _invoke('finalize-payment', {
        'payment_intent_id': paymentIntentId,
      });
      final paymentId = data['payment_id'] as String?;
      if (data['status'] == 'paid' && paymentId != null) return paymentId;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    throw const PaymentServiceException(
      'Your payment is still processing. '
      'It will appear in Payment History shortly.',
    );
  }

  /// Returns the money in Stripe for a cancelled, paid booking.
  Future<void> refundBookingPayment(String bookingId) async {
    await _invoke('refund-booking-payment', {'booking_id': bookingId});
  }

  Future<Map<String, dynamic>> _invoke(
    String function,
    Map<String, dynamic> body,
  ) async {
    _ensureAuthenticated();
    try {
      final response = await _client.functions.invoke(function, body: body);
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      return <String, dynamic>{};
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Payment service is unavailable. Please try again.';
      throw PaymentServiceException(message);
    } on SocketException {
      throw const PaymentServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } on PaymentServiceException {
      rethrow;
    } catch (_) {
      throw const PaymentServiceException(
        'Payment service is unavailable. Please try again.',
      );
    }
  }
}
