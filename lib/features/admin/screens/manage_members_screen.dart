import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManageMembersScreen extends StatefulWidget {
  const ManageMembersScreen({super.key});

  @override
  State<ManageMembersScreen> createState() => _ManageMembersScreenState();
}

class _ManageMembersScreenState extends State<ManageMembersScreen> {
  List<Map<String, dynamic>> _members = [];
  bool _loading = true;
  String? _error;
  String _query = '';
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await AdminDataService.members();
      if (!mounted) return;
      setState(() {
        _members = rows;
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

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    return _members.where((m) {
      final matches = q.isEmpty ||
          m['name'].toString().toLowerCase().contains(q) ||
          m['id'].toString().toLowerCase().contains(q) ||
          m['phone'].toString().toLowerCase().contains(q);
      return matches && (_filter == 'All' || m['status'] == _filter);
    }).toList();
  }

  String _initials(String name) {
    final parts =
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// A member who is Active or Expired can be suspended;
  /// a Suspended / Inactive member can be activated.
  bool _canSuspend(Map<String, dynamic> m) =>
      m['status'] == 'Active' || m['status'] == 'Expired';

  Future<void> _toggle(Map<String, dynamic> m) async {
    final suspend = _canSuspend(m);
    final ok = await showConfirmDialog(
      context,
      title: suspend ? 'Suspend member?' : 'Activate member?',
      message: suspend
          ? '${m['name']} will lose access to club facilities.'
          : '${m['name']} will regain access to club facilities.',
      confirmLabel: suspend ? 'Suspend' : 'Activate',
      danger: suspend,
    );
    if (ok != true || !mounted) return;

    final done = await adminRun(
      context,
          () => AdminDataService.setMemberStatus(
        '${m['uuid']}',
        suspend ? 'suspended' : 'active',
      ),
      success: '${m['name']} ${suspend ? 'suspended' : 'activated'}',
    );
    if (done) await _load();
  }

  void _details(Map<String, dynamic> m) {
    final suspend = _canSuspend(m);
    showDetailsSheet(
      context,
      title: '${m['name']}',
      status: '${m['status']}',
      rows: {
        'Member ID': '${m['id']}',
        'Phone': '${m['phone']}',
        'Account': '${m['account']}',
        'Plan': '${m['plan']}',
        'Plan started': '${m['start']}',
        'Plan expires': '${m['expiry']}',
        'Days left': m['daysLeft'] == null ? '—' : '${m['daysLeft']} days',
        'Joined': '${m['joined']}',
      },
      actions: [
        AdminPrimaryButton(
          label: suspend ? 'Suspend Member' : 'Activate Member',
          icon: suspend ? Icons.block : Icons.check_circle_outline,
          outlined: suspend,
          danger: suspend,
          onPressed: () {
            Navigator.pop(context);
            _toggle(m);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return AdminScaffold(
      eyebrow: '${_members.length} members',
      title: 'Manage Members',
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            AdminSearchField(
              hint: 'Search by name, ID or phone',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            FilterChipsRow(
              options: const [
                'All',
                'Active',
                'Expired',
                'Suspended',
                'Inactive',
              ],
              selected: _filter,
              onSelected: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const AdminEmptyState(message: 'No members match your search'),
            for (final m in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminCard(
                  onTap: () => _details(m),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.midnightBlack,
                        child: Text(
                          _initials('${m['name']}'),
                          style: const TextStyle(
                            color: AppColors.limeNeon,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${m['id']} • ${m['plan']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusChip('${m['status']}'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}