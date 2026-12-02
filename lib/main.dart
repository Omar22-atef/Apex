import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/stripe_config.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';

const String supabaseUrl = 'https://coyqimoaxhivnsttgijk.supabase.co';
const String supabasePublishableKey = 'sb_publishable_N-o_rYzhcO9-2bXHouu4Hg_ZiRBIk4G';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  // Stripe PaymentSheet (Android / iOS only; skipped elsewhere).
  await StripeConfig.init();

  runApp(const MyApp());
}

/// Allows mouse drag scrolling on desktop, web, and emulators.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Club',
      theme: AppTheme.lightTheme,
      scrollBehavior: const AppScrollBehavior(),
      initialRoute: AppRoutes.home, // -> AuthGate
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}