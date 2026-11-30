import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/summary_row.dart';
import '../../auth/models/member_model.dart';
import '../../auth/services/auth_controller.dart';
import '../models/membership_summary.dart';
import '../services/profile_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = AuthController.instance;
  late Future<MembershipSummary?> _membershipFuture =
  ProfileService.fetchCurrentMembership();

  Future<void> _refresh() async {
    final future = ProfileService.fetchCurrentMembership();
    setState(() => _membershipFuture = future);
    await _auth.refreshMember();
    try {
      await future;
    } catch (_) {
      // The membership card shows the error itself
    }
  }

  Future<void> _confirmLogout() async {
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

    if (confirmed != true) return;
    await _auth.logout();
    if (!mounted) return;
    // Back to the AuthGate, which now shows the Login screen
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final member = _auth.currentMember;
        if (member == null) return const Scaffold();

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Profile'),
            actions: [
              IconButton(
                tooltip: 'Edit profile',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.editProfile),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            color: AppColors.midnightBlack,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: [
                _ProfileHeader(member: member),
                const SizedBox(height: AppSpacing.sectionSpacing),

                const SectionHeader(title: 'Membership'),
                const SizedBox(height: AppSpacing.spaceSm),
                FutureBuilder<MembershipSummary?>(
                  future: _membershipFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Card(
                        child: SizedBox(
                          height: 110,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return const _MessageCard(
                        icon: Icons.wifi_off,
                        message:
                        'Could not load your membership. Pull down to retry.',
                      );
                    }
                    return _MembershipCard(membership: snapshot.data);
                  },
                ),
                const SizedBox(height: AppSpacing.sectionSpacing),

                const SectionHeader(title: 'Personal information'),
                const SizedBox(height: AppSpacing.spaceSm),
                _InfoCard(member: member),
                const SizedBox(height: AppSpacing.sectionSpacing),

                OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.editProfile),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Profile'),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                TextButton.icon(
                  onPressed: _confirmLogout,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log Out'),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Header: avatar + name + email + membership number
// -----------------------------------------------------------------------------

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.member});

  final Member member;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.midnightBlack,
        borderRadius: AppRadius.extraLarge,
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.limeNeon,
              shape: BoxShape.circle,
              boxShadow: AppEffects.limeActiveGlow,
            ),
            child: Text(
              member.initials,
              style: AppTextStyles.headlineSmall.copyWith(
                color: AppColors.midnightBlack,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.headlineSmall.copyWith(
                    color: AppColors.pureWhite,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  member.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                if (member.membershipNumber != null) ...[
                  const SizedBox(height: AppSpacing.spaceSm),
                  StatusPill(
                    label: member.membershipNumber!,
                    color: AppColors.limeNeon,
                    backgroundColor:
                    AppColors.limeNeon.withValues(alpha: 0.15),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Membership card: plan, status, dates
// -----------------------------------------------------------------------------

class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.membership});

  final MembershipSummary? membership;

  Color _statusColor(MembershipSummaryStatus status) {
    switch (status) {
      case MembershipSummaryStatus.active:
        return AppColors.secondary;
      case MembershipSummaryStatus.expired:
        return AppColors.error;
      case MembershipSummaryStatus.none:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = membership;
    final status = m?.status ?? MembershipSummaryStatus.none;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    m?.planName ?? 'No active membership',
                    style: AppTextStyles.headlineSmall,
                  ),
                ),
                StatusPill(
                  label: status.label,
                  color: _statusColor(status),
                  showDot: true,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            if (m != null) ...[
              SummaryRow(
                label: 'Valid from',
                value: AppFormatters.date(m.startDate),
              ),
              SummaryRow(
                label: 'Expires on',
                value: AppFormatters.date(m.endDate),
                bold: true,
                valueColor: m.isActive ? null : AppColors.error,
              ),
              if (m.isActive)
                SummaryRow(
                  label: 'Days remaining',
                  value: '${m.daysRemaining} days',
                ),
            ] else
              Text(
                'Choose a plan to activate your club membership.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            if (status != MembershipSummaryStatus.active) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pushNamed(
                  m == null ? AppRoutes.membershipPlans : AppRoutes.renewal,
                ),
                child: Text(m == null ? 'Browse Plans' : 'Renew Membership'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Personal information
// -----------------------------------------------------------------------------

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.member});

  final Member member;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.cardPadding),
        child: Column(
          children: [
            _InfoRow(
              icon: Icons.person_outline,
              label: 'Full name',
              value: member.fullName,
            ),
            const Divider(),
            _InfoRow(
              icon: Icons.mail_outline,
              label: 'Email',
              value: member.email,
            ),
            const Divider(),
            _InfoRow(
              icon: Icons.phone_outlined,
              label: 'Phone',
              value: member.phone ?? 'Not added',
            ),
            const Divider(),
            _InfoRow(
              icon: Icons.badge_outlined,
              label: 'Membership number',
              value: member.membershipNumber ?? '—',
            ),
            const Divider(),
            _InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Member since',
              value: AppFormatters.date(member.joinDate.toLocal()),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.itemSpacing),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.itemSpacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(value, style: AppTextStyles.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textMuted),
            const SizedBox(width: AppSpacing.itemSpacing),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}