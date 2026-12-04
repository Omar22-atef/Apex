import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/stripe_config.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';

import 'package:google_sign_in/google_sign_in.dart';

const String supabaseUrl = 'https://coyqimoaxhivnsttgijk.supabase.co';
const String supabasePublishableKey = 'sb_publishable_N-o_rYzhcO9-2bXHouu4Hg_ZiRBIk4G';

const String googleWebClientId =
    '1042391072884-9feh6tg26msgbvh73ud47bbv33psoh9c.apps.googleusercontent.com';

const String googleIosClientId =
    '1042391072884-i9sebd0iob6g2j7prjt83p3tpmrs43oi.apps.googleusercontent.com';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  // Initialize Google Sign-In
  await GoogleSignIn.instance.initialize(
    clientId: googleIosClientId,
    serverClientId: googleWebClientId,
  );

  // Stripe PaymentSheet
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
      title: 'Apex',
      theme: AppTheme.lightTheme,
      scrollBehavior: const AppScrollBehavior(),
      initialRoute: AppRoutes.home, // -> AuthGate
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}