import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManagePaymentsScreen extends StatefulWidget {
  const ManagePaymentsScreen({super.key});

  @override
  State<ManagePaymentsScreen> createState() => _ManagePaymentsScreenState();
}

class _ManagePaymentsScreenState extends State<ManagePaymentsScreen> {
  List<Map<String, dynamic>> _payments = [];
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
      final rows = await AdminDataService.payments();
      if (!mounted) return;
      setState(() {
        _payments = rows;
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

  num _sum(String status) => _payments
      .where((p) => p['status'] == status)
      .fold<num>(0, (a, p) => a + ((p['amount'] as num?) ?? 0));

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    return _payments.where((p) {
      final matches = q.isEmpty ||
          p['member'].toString().toLowerCase().contains(q) ||
          p['memberId'].toString().toLowerCase().contains(q) ||
          p['id'].toString().toLowerCase().contains(q);
      return matches && (_filter == 'All' || p['status'] == _filter);
    }).toList();
  }

  /// Payment details: no Stripe reference, and only one time field.
  void _details(Map<String, dynamic> p) {
    final extra = (p['extra'] as Map?)?.map(
          (k, v) => MapEntry('$k', '$v'),
    ) ??
        <String, String>{};
    showDetailsSheet(
      context,
      title: '\$${adminMoney(p['amount'])}',
      status: '${p['status']}',
      rows: {
        'Receipt': '${p['id']}',
        'Member': '${p['member']}',
        'Member ID': '${p['memberId']}',
        'Phone': '${p['phone']}',
        'Type': '${p['type']}',
        ...extra,
        'Amount': '\$${adminMoney(p['amount'])}',
        'Paid on': '${p['paidAt']}',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return AdminScaffold(
      eyebrow: '${_payments.length} transactions',
      title: 'Manage Payments',
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: AdminCard(
                    dark: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Collected',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '\$${adminMoney(_sum('Paid'))}',
                          style: const TextStyle(
                            color: AppColors.limeNeon,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AdminCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Refunded',
                          style: TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '\$${adminMoney(_sum('Refunded'))}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AdminSearchField(
              hint: 'Search member name, ID or receipt',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            FilterChipsRow(
              options: const ['All', 'Paid', 'Pending', 'Refunded', 'Failed'],
              selected: _filter,
              onSelected: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty) const AdminEmptyState(message: 'No payments found'),
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminCard(
                  onTap: () => _details(p),
                  child: Row(
                    children: [
                      IconBox(
                        p['status'] == 'Refunded'
                            ? Icons.undo
                            : Icons.receipt_long_outlined,
                        dark: false,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${p['member']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '${p['memberId']} • ${p['type']} • ${p['date']}',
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '\$${adminMoney(p['amount'])}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          StatusChip('${p['status']}'),
                        ],
                      ),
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