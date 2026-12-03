import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/widgets/logout_button.dart';
import '../models/admin_dashboard_model.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';
import '../widgets/admin_navigation.dart';
import '../widgets/dashboard_charts.dart';
import '../widgets/dashboard_stat_card.dart';
import 'manage_bookings_screen.dart';
import 'manage_events_screen.dart';
import 'manage_facilities_screen.dart';
import 'manage_guests_screen.dart';
import 'manage_members_screen.dart';
import 'manage_payments_screen.dart';
import 'manage_subscriptions_screen.dart';

/// Maps each admin section to its screen.
Widget _screenFor(AdminSection section) {
  switch (section) {
    case AdminSection.dashboard:
      return const AdminDashboardScreen();
    case AdminSection.members:
      return const ManageMembersScreen();
    case AdminSection.guests:
      return const ManageGuestsScreen();
    case AdminSection.bookings:
      return const ManageBookingsScreen();
    case AdminSection.subscriptions:
      return const ManageSubscriptionsScreen();
    case AdminSection.payments:
      return const ManagePaymentsScreen();
    case AdminSection.events:
      return const ManageEventsScreen();
    case AdminSection.facilities:
      return const ManageFacilitiesScreen();
  }
}

/// 3412 -> "3,412"
String _thousands(num n) {
  final s = n.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final fromEnd = s.length - i;
    buf.write(s[i]);
    if (fromEnd > 1 && fromEnd % 3 == 1 && s[i] != '-') buf.write(',');
  }
  return buf.toString();
}

String _moneyShort(double v) => '\$${_thousands(v)}';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AdminDashboardData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await AdminDataService.dashboard();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AdminServiceException.from(e).message;
        _loading = false;
      });
    }
  }

  /// Opens a section and refreshes the numbers when the admin comes back.
  Future<void> _open(AdminSection section) async {
    if (section == AdminSection.dashboard) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _screenFor(section)),
    );
    if (mounted) _load();
  }

  IconData _activityIcon(String tag) =>
      tag == 'PAID' ? Icons.verified : Icons.sports_tennis;

  @override
  Widget build(BuildContext context) {
    final d = _data;

    return AdminScaffold(
      eyebrow: 'Smart Club Operations',
      title: 'Admin Console',
      actions: [
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() => _loading = d == null);
            _load();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.midnightBlack,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, size: 8, color: AppColors.limeNeon),
                SizedBox(width: 6),
                Text(
                  'LIVE',
                  style: TextStyle(
                    color: AppColors.limeNeon,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        const LogoutButton(),
      ],
      bottomNavigationBar: AdminNavigation(
        current: AdminSection.dashboard,
        onSelected: _open,
      ),
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: () async {
          setState(() => _loading = _data == null);
          await _load();
        },
        child: d == null ? const SizedBox.shrink() : _content(d),
      ),
    );
  }

  Widget _content(AdminDashboardData d) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        MembershipDonutChart(distribution: d.planDistribution),
        const SizedBox(height: 12),
        SizedBox(
          height: 124,
          child: DashboardStatCard(
            dark: true,
            label: 'Total Payments',
            value: _moneyShort(d.totalPayments),
            icon: Icons.payments_outlined,
            caption: '+${_moneyShort(d.paymentsThisMonth)} this month',
            captionIcon: Icons.arrow_upward,
            onTap: () => _open(AdminSection.payments),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionLabel('Analytics'),
        const SizedBox(height: 8),
        RevenueLineChart(labels: d.revenueLabels, values: d.revenueValues),
        const SizedBox(height: 12),
        BookingsBarChart(labels: d.bookingLabels, values: d.bookingValues),
        const SizedBox(height: 24),
        const _SectionLabel('Quick Management'),
        const SizedBox(height: 8),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 72,
          ),
          children: [
            for (final section in AdminSection.manageable)
              _QuickTile(
                section: section,
                lime: section == AdminSection.guests,
                onTap: () => _open(section),
              ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionLabel('Recent Activity'),
        const SizedBox(height: 8),
        if (d.activity.isEmpty)
          const AdminEmptyState(message: 'No recent activity'),
        for (final item in d.activity)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AdminCard(
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: item['tag'] == 'PAID'
                          ? AppColors.midnightBlack
                          : AppColors.surfaceContainer,
                    ),
                    child: Icon(
                      _activityIcon(item['tag'] ?? ''),
                      size: 20,
                      color: item['tag'] == 'PAID'
                          ? AppColors.limeNeon
                          : AppColors.midnightBlack,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          item['sub'] ?? '',
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusChip(
                    item['tag'] ?? '',
                    tone: item['tag'] == 'PAID'
                        ? ChipTone.success
                        : ChipTone.neutral,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w700,
        color: AppColors.onSurfaceVariant,
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.section,
    required this.onTap,
    this.lime = false,
  });

  final AdminSection section;
  final VoidCallback onTap;
  final bool lime;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              IconBox(section.icon, lime: lime, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      section.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}