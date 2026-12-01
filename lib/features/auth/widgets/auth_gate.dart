import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/main_shell_screen.dart';
import '../../admin/screens/admin_dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../services/auth_controller.dart';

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
              return const AdminDashboardScreen();
            }

            return const MainShellScreen();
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
