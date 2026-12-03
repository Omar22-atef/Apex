import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_service_base.dart';
import 'admin_common_widgets.dart';

/// 12 -> "12", 12.5 -> "12.50".
String adminMoney(dynamic v) {
  final n = (v as num?) ?? 0;
  return n % 1 == 0 ? n.toInt().toString() : n.toStringAsFixed(2);
}

/// Shows a spinner while loading, an error with Retry, or [child].
/// Pull-to-refresh is enabled when [onRefresh] is given.
class AdminStateView extends StatelessWidget {
  const AdminStateView({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.child,
  });

  final bool loading;
  final String? error;
  final Future<void> Function() onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              AdminPrimaryButton(label: 'Retry', icon: Icons.refresh, onPressed: onRetry),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(onRefresh: onRetry, child: child);
  }
}

/// Runs a write [action]; shows a friendly SnackBar on failure.
/// Returns true when it succeeded.
Future<bool> adminRun(
    BuildContext context,
    Future<void> Function() action, {
      String? success,
    }) async {
  try {
    await action();
    if (context.mounted && success != null) showAdminSnack(context, success);
    return true;
  } catch (e) {
    final msg = AdminServiceException.from(e).message;
    if (context.mounted) showAdminSnack(context, msg);
    return false;
  }
}