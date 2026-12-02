import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

/// Stripe setup for the app.
///
/// The publishable key is safe to ship in the app (pk_test_...).
/// The SECRET key must never be here: it lives only in the Supabase
/// Edge Function secrets (STRIPE_SECRET_KEY).
///
/// You can also pass the key at run time:
///   flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_xxx
class StripeConfig {
  StripeConfig._();

  static const String publishableKey = String.fromEnvironment(
    'STRIPE_PUBLISHABLE_KEY',
    defaultValue: 'pk_test_51UhrJlLLuZnoVKXexmnjfOnTi0qB7UliEiTpwlSL2oRPqu3clbY71GCGhcYVnmKds7humXD2rjB6Q4cqhtJQJLTr00XhOb4ncp',
  );

  static const String merchantDisplayName = 'Smart Club';

  /// Test cards (Stripe test mode).
  static const String successTestCard = '4242 4242 4242 4242';
  static const String declinedTestCard = '4000 0000 0000 0002';

  static bool _initialized = false;

  /// The PaymentSheet only exists on Android and iOS.
  /// On web / Windows / macOS the rest of the app keeps working,
  /// only the "Pay" button shows a message.
  static bool get isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static bool get isKeyConfigured =>
      publishableKey.startsWith('pk_') && !publishableKey.contains('REPLACE');

  static bool get isReady => _initialized;

  /// Call once in `main()` after `WidgetsFlutterBinding.ensureInitialized()`.
  static Future<void> init() async {
    if (!isSupportedPlatform || !isKeyConfigured) return;
    try {
      Stripe.publishableKey = publishableKey;
      await Stripe.instance.applySettings();
      _initialized = true;
    } catch (e) {
      debugPrint('Stripe init failed: $e');
    }
  }
}
