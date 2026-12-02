import 'package:flutter/material.dart';

import '../../../core/config/stripe_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../shared/widgets/section_header.dart';
import '../models/payment_request_model.dart';
import '../services/payment_controller.dart';
import '../widgets/order_summary_card.dart';

/// Checkout screen used by memberships, renewals and facility bookings.
/// The card form itself is Stripe's PaymentSheet (opened by "Pay").
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.request});

  final PaymentRequest request;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final PaymentController _controller = PaymentController.instance;
  bool _isProcessing = false;
  String? _errorMessage;

  Future<void> _pay() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    final result = await _controller.checkout(widget.request);
    if (!mounted) return;

    final payment = result.payment;
    if (result.isSuccess && payment != null) {
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.paymentConfirmation,
        arguments: PaymentReceiptArgs(payment: payment, isNewPayment: true),
      );
      return;
    }

    setState(() {
      _isProcessing = false;
      _errorMessage =
          result.outcome == PaymentOutcome.failed ? result.message : null;
    });

    if (result.outcome == PaymentOutcome.cancelled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.request.isBooking
                ? 'Payment cancelled — the time slot was released.'
                : 'Payment cancelled.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPay = StripeConfig.isSupportedPlatform && StripeConfig.isReady;

    return PopScope(
      canPop: !_isProcessing,
      child: Scaffold(
        appBar: AppBar(title: const Text('Payment')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.spaceSm,
            AppSpacing.gutter,
            AppSpacing.space2xl,
          ),
          children: [
            OrderSummaryCard(request: widget.request),
            const SizedBox(height: AppSpacing.sectionSpacing),
            const SectionHeader(title: 'Payment Method'),
            const SizedBox(height: AppSpacing.itemSpacing),
            const _StripeMethodCard(),
            if (widget.request.isBooking) ...[
              const SizedBox(height: AppSpacing.itemSpacing),
              const _InfoNote(
                icon: Icons.schedule_outlined,
                text: 'Your slot is held while you pay. If you cancel, '
                    'it becomes available again.',
              ),
            ],
            if (!canPay) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              _Banner(
                color: AppColors.warning,
                background: AppColors.warningContainer,
                icon: Icons.phone_android_outlined,
                message: StripeConfig.isSupportedPlatform
                    ? 'Stripe is not configured yet. Add the publishable '
                        'key in lib/core/config/stripe_config.dart.'
                    : 'Card payments work on the Android / iOS app. '
                        'Run the app on a phone or emulator to pay.',
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              _Banner(
                color: AppColors.onErrorContainer,
                background: AppColors.errorContainer,
                icon: Icons.error_outline,
                message: _errorMessage!,
              ),
            ],
            const SizedBox(height: AppSpacing.spaceMd),
            const _TestCardsNotice(),
            const SizedBox(height: AppSpacing.spaceMd),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
                Flexible(
                  child: Text(
                    'Secured by Stripe — test mode, no real money is charged',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: ElevatedButton(
              onPressed: _isProcessing || !canPay ? null : _pay,
              child: _isProcessing
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.midnightBlack,
                          ),
                        ),
                        SizedBox(width: AppSpacing.itemSpacing),
                        Text('Processing payment...'),
                      ],
                    )
                  : Text(
                      'Pay ${AppFormatters.currency(widget.request.amount)}',
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StripeMethodCard extends StatelessWidget {
  const _StripeMethodCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: AppRadius.large,
        border: Border.all(color: AppColors.midnightBlack, width: 1.5),
        boxShadow: AppEffects.limeActiveGlow,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.midnightBlack,
              borderRadius: AppRadius.medium,
            ),
            child: const Icon(Icons.credit_card, color: AppColors.limeNeon),
          ),
          const SizedBox(width: AppSpacing.itemSpacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Credit / Debit Card',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Visa, Mastercard — you enter the card on the next step',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.radio_button_checked, color: AppColors.midnightBlack),
        ],
      ),
    );
  }
}

class _TestCardsNotice extends StatelessWidget {
  const _TestCardsNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.itemSpacing),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: AppRadius.medium,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TEST CARDS',
            style: AppTextStyles.labelCaps.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            '${StripeConfig.successTestCard} → approved\n'
            '${StripeConfig.declinedTestCard} → declined\n'
            'Any future expiry date, any CVC.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.background,
    required this.icon,
    required this.message,
  });

  final Color color;
  final Color background;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.itemSpacing),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.medium,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: AppSpacing.spaceSm),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
