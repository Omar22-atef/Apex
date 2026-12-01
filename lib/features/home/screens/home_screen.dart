import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../auth/widgets/auth_gate.dart';
import '../widgets/home_feature_chip.dart';
import '../../../core/widgets/app_logo.dart';

/// Landing screen shown first to guests.
/// Logged-in users are forwarded to [AuthGate] automatically.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;

    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      initialData: AuthState(AuthChangeEvent.initialSession, auth.currentSession),
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? auth.currentSession;
        if (session != null) return const AuthGate();
        return const _LandingView();
      },
    );
  }
}

class _LandingView extends StatelessWidget {
  const _LandingView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.midnightBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background image (falls back to plain dark if asset is missing)
        Image.asset(
        'assets/images/home_bg.jpg',
        fit: BoxFit.cover,
        alignment: const Alignment(-0.35, 0), // keeps the man in frame
        errorBuilder: (_, __, ___) =>
        const ColoredBox(color: AppColors.midnightBlack),
      ),

          // Dark gradient so text stays readable on any photo
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.midnightBlack.withValues(alpha: 0.35),
                  AppColors.midnightBlack.withValues(alpha: 0.65),
                  AppColors.midnightBlack.withValues(alpha: 0.95),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Brand
                  const AppLogo(height: 26),

                  const Spacer(),

                  // Headline
                  Text(
                    'Your club,\nin your pocket.',
                    style: AppTextStyles.displayLarge.copyWith(
                      color: AppColors.pureWhite,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Book facilities, join events, invite guests and manage '
                        'your membership in one place.',
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: AppColors.pureWhite.withValues(alpha: 0.8),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      HomeFeatureChip(icon: Icons.event_available, label: 'Bookings'),
                      HomeFeatureChip(icon: Icons.celebration_outlined, label: 'Events'),
                      HomeFeatureChip(icon: Icons.confirmation_number_outlined, label: 'Guest passes'),
                      HomeFeatureChip(icon: Icons.card_membership, label: 'Membership'),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // Primary action (uses elevatedButtonTheme: lime pill)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.register),
                      child: const Text('Get Started'),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Secondary action (outlined, recolored for dark background)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.pureWhite,
                        side: BorderSide(
                          color: AppColors.pureWhite.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.login),
                      child: const Text('Log in'),
                    ),
                  ),

                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor:
                        AppColors.pureWhite.withValues(alpha: 0.7),
                      ),
                      onPressed: () => Navigator.pushNamed(
                          context, AppRoutes.forgotPassword),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}