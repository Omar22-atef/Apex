import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/auth_controller.dart';

/// Small round logout button with a confirmation dialog.
/// Usable in any header (admin console, profile, ...).
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  /// Shared logic: confirm -> sign out -> back to the AuthGate (Login).
  static Future<void> confirmAndLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to use the app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await AuthController.instance.logout();
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Log out',
      onPressed: () => confirmAndLogout(context),
      icon: const Icon(Icons.logout_rounded, size: 20),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.pureWhite,
        foregroundColor: AppColors.midnightBlack,
        side: const BorderSide(color: AppColors.borderLight),
      ),
    );
  }
}