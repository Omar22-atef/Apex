import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/main_shell_screen.dart';
import '../../admin/screens/admin_dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../services/auth_controller.dart';
import '../../../core/routes/app_routes.dart';

/// Decides what the user sees:
/// no session -> Login, admin -> Admin Dashboard, member -> Member app.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = AuthController.instance;
  late final Future<void> _restore = _auth.restoreSession();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _restore,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _SplashView();
        }
        return ListenableBuilder(
          listenable: _auth,
          builder: (context, _) {
            final member = _auth.currentMember;
            if (member == null) return const LoginScreen();

            // TODO (Home step): replace these temporary buttons
            if (member.isAdmin) {
              return const _TestOverlayButton(
                isLogout: true,
                child: AdminDashboardScreen(),
              );
            }
            return const _TestOverlayButton(
              isLogout: false,
              child: MainShellScreen(),
            );
          },
        );
      },
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.midnightBlack,
      body: Center(
        child: CircularProgressIndicator(color: AppColors.limeNeon),
      ),
    );
  }
}

/// Temporary logout button for testing.
/// Temporary test button: members -> Profile, admins -> Logout.
class _TestOverlayButton extends StatelessWidget {
  const _TestOverlayButton({required this.child, required this.isLogout});

  final Widget child;
  final bool isLogout;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          left: 12,
          bottom: 90,
          child: FloatingActionButton.small(
            heroTag: 'test_overlay_button',
            backgroundColor: isLogout ? AppColors.error : AppColors.limeNeon,
            foregroundColor:
            isLogout ? AppColors.pureWhite : AppColors.midnightBlack,
            tooltip: isLogout ? 'Logout (test)' : 'My Profile',
            onPressed: () {
              if (isLogout) {
                AuthController.instance.logout();
              } else {
                Navigator.of(context).pushNamed(AppRoutes.profile);
              }
            },
            child: Icon(isLogout ? Icons.logout : Icons.person),
          ),
        ),
      ],
    );
  }
}