import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManageGuestsScreen extends StatefulWidget {
  const ManageGuestsScreen({super.key});

  @override
  State<ManageGuestsScreen> createState() => _ManageGuestsScreenState();
}

class _ManageGuestsScreenState extends State<ManageGuestsScreen> {
  List<Map<String, dynamic>> _guests = [];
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
      final rows = await AdminDataService.guests();
      if (!mounted) return;
      setState(() {
        _guests = rows;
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
    return _guests.where((g) {
      final matches = q.isEmpty ||
          g['name'].toString().toLowerCase().contains(q) ||
          g['phone'].toString().toLowerCase().contains(q) ||
          g['memberId'].toString().toLowerCase().contains(q) ||
          g['invitedBy'].toString().toLowerCase().contains(q);
      return matches && (_filter == 'All' || g['status'] == _filter);
    }).toList();
  }

  void _details(Map<String, dynamic> g) {
    showDetailsSheet(
      context,
      title: '${g['name']}',
      subtitle: 'Visitor',
      status: '${g['status']}',
      rows: {
        'Visitor name': '${g['name']}',
        'Visitor phone': '${g['phone']}',
        'Visit date': '${g['date']}',
        'Invitation code': '${g['code']}',
        'Created': '${g['created']}',
        'Expires': '${g['expires']}',
        'Invited by': '${g['invitedBy']}',
        'Member ID': '${g['memberId']}',
        'Member phone': '${g['memberPhone']}',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return AdminScaffold(
      eyebrow: '${_guests.length} invitations',
      title: 'Guest Invitations',
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            AdminSearchField(
              hint: 'Search guest, phone or member name / ID',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            FilterChipsRow(
              options: const ['All', 'Active', 'Expired'],
              selected: _filter,
              onSelected: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const AdminEmptyState(message: 'No invitations found'),
            for (final g in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminCard(
                  onTap: () => _details(g),
                  child: Row(
                    children: [
                      const IconBox(Icons.qr_code_2, lime: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${g['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'By ${g['invitedBy']} (${g['memberId']}) • ${g['date']}',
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
                      StatusChip('${g['status']}'),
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