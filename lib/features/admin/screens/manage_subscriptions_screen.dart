import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManageSubscriptionsScreen extends StatefulWidget {
  const ManageSubscriptionsScreen({super.key});

  @override
  State<ManageSubscriptionsScreen> createState() =>
      _ManageSubscriptionsScreenState();
}

class _ManageSubscriptionsScreenState extends State<ManageSubscriptionsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));

  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _subs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        AdminDataService.plans(),
        AdminDataService.subscriptions(),
      ]);
      if (!mounted) return;
      setState(() {
        _plans = results[0];
        _subs = results[1];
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

  List<FormFieldSpec> _planFields([Map<String, dynamic>? p]) => [
    FormFieldSpec('name', 'Plan name', initial: '${p?['name'] ?? ''}'),
    FormFieldSpec(
      'price',
      'Price (\$)',
      initial: p == null ? '' : adminMoney(p['price']),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
    ),
    FormFieldSpec(
      'days',
      'Duration (days)',
      initial: p == null ? '' : '${p['durationDays']}',
      keyboard: TextInputType.number,
    ),
    FormFieldSpec(
      'guests',
      'Guest passes per month',
      initial: p == null ? '' : '${p['maxGuests']}',
      keyboard: TextInputType.number,
    ),
  ];

  Future<void> _editPlan([Map<String, dynamic>? plan]) async {
    final r = await showAdminFormSheet(
      context,
      title: plan == null ? 'New Membership Plan' : 'Edit ${plan['name']}',
      fields: _planFields(plan),
      submitLabel: plan == null ? 'Create Plan' : 'Save Changes',
    );
    if (r == null || !mounted) return;

    final done = await adminRun(
      context,
          () => plan == null
          ? AdminDataService.createPlan(r.values)
          : AdminDataService.updatePlan(plan['id'], r.values),
      success: plan == null ? 'Plan created' : 'Plan updated',
    );
    if (done) await _load();
  }

  Future<void> _togglePlan(Map<String, dynamic> p, bool active) async {
    final done = await adminRun(
      context,
          () => AdminDataService.setPlanActive(p['id'], active),
      success: '${p['name']} ${active ? 'is now visible to members' : 'hidden from members'}',
    );
    if (done) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      eyebrow: '${_plans.length} plans • ${_subs.length} subscriptions',
      title: 'Subscriptions',
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
        onPressed: () => _editPlan(),
        icon: const Icon(Icons.add),
        label: const Text(
          'New Plan',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      )
          : null,
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            labelColor: AppColors.midnightBlack,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.midnightBlack,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
            tabs: const [Tab(text: 'Membership Plans'), Tab(text: 'Subscriptions')],
          ),
          Expanded(
            child: AdminStateView(
              loading: _loading,
              error: _error,
              onRetry: _load,
              child: TabBarView(
                controller: _tabs,
                children: [_plansTab(), _subsTab()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _subDetails(Map<String, dynamic> s) {
    showDetailsSheet(
      context,
      title: '${s['name']}',
      status: '${s['status']}',
      rows: {
        'Member ID': '${s['memberId']}',
        'Member phone': '${s['phone']}',
        'Plan': '${s['plan']}',
        'Plan price': s['price'] == null ? '—' : '\$${adminMoney(s['price'])}',
        'Plan length': s['durationDays'] == null ? '—' : '${s['durationDays']} days',
        'Starts': '${s['start']}',
        'Ends': '${s['expiry']}',
        'Days left': s['daysLeft'] == null ? '—' : '${s['daysLeft']} days',
        'Created': '${s['created']}',
      },
    );
  }

  Widget _plansTab() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (_plans.isEmpty) const AdminEmptyState(message: 'No plans yet'),
        for (final p in _plans)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBox(Icons.card_membership_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${p['name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              '${p['duration']}',
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '\$${adminMoney(p['price'])}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${p['perks']}',
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      StatusChip(
                        p['active'] == true ? 'Active' : 'Inactive',
                        tone: p['active'] == true
                            ? ChipTone.success
                            : ChipTone.neutral,
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _editPlan(p),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.midnightBlack,
                        ),
                      ),
                      Switch(
                        value: p['active'] == true,
                        thumbColor:
                        const WidgetStatePropertyAll(AppColors.midnightBlack),
                        activeTrackColor: AppColors.limeNeon,
                        inactiveTrackColor: AppColors.surfaceContainer,
                        trackOutlineColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                        onChanged: (v) => _togglePlan(p, v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _subsTab() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const AdminCard(
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: AppColors.textMuted),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Subscriptions are created automatically when a member pays '
                      'for a plan, so they are read-only here.',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_subs.isEmpty) const AdminEmptyState(message: 'No subscriptions yet'),
        for (final s in _subs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AdminCard(
              onTap: () => _subDetails(s),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.surfaceContainer,
                    child: Text(
                      '${s['name']}'.isEmpty ? '?' : '${s['name']}'[0],
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${s['memberId']} • ${s['plan']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${s['start']} → ${s['expiry']}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusChip('${s['status']}'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}