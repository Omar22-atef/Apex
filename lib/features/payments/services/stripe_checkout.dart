import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:material_ui/material_ui.dart' as material_ui;

import '../../../core/config/stripe_config.dart';
import '../../../core/constants/app_colors.dart';

enum StripeCheckoutStatus { completed, canceled, failed }

class StripeCheckoutResult {
  const StripeCheckoutResult(this.status, [this.message]);

  final StripeCheckoutStatus status;
  final String? message;
}

/// Shows Stripe's PaymentSheet (card form, 3-D Secure, errors...).
/// Card numbers never touch our app or our database.
class StripeCheckout {
  StripeCheckout._();

  static Future<StripeCheckoutResult> present({
    required String clientSecret,
    String? customerName,
  }) async {
    if (!StripeConfig.isSupportedPlatform) {
      return const StripeCheckoutResult(
        StripeCheckoutStatus.failed,
        'Card payments are available on the Android and iOS app only.',
      );
    }
    if (!StripeConfig.isReady) {
      return const StripeCheckoutResult(
        StripeCheckoutStatus.failed,
        'Stripe is not configured. Add your publishable key in StripeConfig.',
      );
    }

    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: StripeConfig.merchantDisplayName,
          style: material_ui.ThemeMode.light,
          billingDetails: customerName == null
              ? null
              : BillingDetails(name: customerName),
          appearance: const PaymentSheetAppearance(
            colors: PaymentSheetAppearanceColors(
              primary: AppColors.midnightBlack,
            ),
            primaryButton: PaymentSheetPrimaryButtonAppearance(
              colors: PaymentSheetPrimaryButtonTheme(
                light: PaymentSheetPrimaryButtonThemeColors(
                  background: AppColors.limeNeon,
                  text: AppColors.midnightBlack,
                ),
              ),
            ),
          ),
        ),
      );

      await Stripe.instance.presentPaymentSheet();
      return const StripeCheckoutResult(StripeCheckoutStatus.completed);
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        return const StripeCheckoutResult(StripeCheckoutStatus.canceled);
      }
      return StripeCheckoutResult(
        StripeCheckoutStatus.failed,
        e.error.localizedMessage ?? e.error.message ?? 'Payment failed.',
      );
    } catch (e) {
      return StripeCheckoutResult(
        StripeCheckoutStatus.failed,
        'Payment failed. Please try again.',
      );
    }
  }
}
