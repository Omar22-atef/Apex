import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManageBookingsScreen extends StatefulWidget {
  const ManageBookingsScreen({super.key});

  @override
  State<ManageBookingsScreen> createState() => _ManageBookingsScreenState();
}

class _ManageBookingsScreenState extends State<ManageBookingsScreen> {
  List<Map<String, dynamic>> _bookings = [];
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
      final rows = await AdminDataService.bookings();
      if (!mounted) return;
      setState(() {
        _bookings = rows;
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
    return _bookings.where((b) {
      final matches = q.isEmpty ||
          b['facility'].toString().toLowerCase().contains(q) ||
          b['member'].toString().toLowerCase().contains(q) ||
          b['memberId'].toString().toLowerCase().contains(q) ||
          b['id'].toString().toLowerCase().contains(q);
      return matches && (_filter == 'All' || b['status'] == _filter);
    }).toList();
  }

  bool _isOpen(Map<String, dynamic> b) =>
      b['status'] == 'Pending' || b['status'] == 'Confirmed';

  Future<void> _cancel(Map<String, dynamic> b) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Cancel booking?',
      message: '${b['id']} for ${b['member']} will be cancelled. '
          'If it was paid, the payment will be refunded.',
      confirmLabel: 'Cancel booking',
      danger: true,
    );
    if (ok != true || !mounted) return;

    String? warning;
    final done = await adminRun(context, () async {
      warning = await AdminDataService.cancelBooking('${b['uuid']}');
    });
    if (!mounted) return;
    if (done) {
      final w = warning;
      showAdminSnack(context, w ?? 'Booking ${b['id']} cancelled');
      await _load();
    }
  }

  Future<void> _complete(Map<String, dynamic> b) async {
    final done = await adminRun(
      context,
          () => AdminDataService.completeBooking('${b['uuid']}'),
      success: 'Booking ${b['id']} marked as completed',
    );
    if (done) await _load();
  }

  void _details(Map<String, dynamic> b) {
    showDetailsSheet(
      context,
      title: '${b['facility']}',
      status: '${b['status']}',
      rows: {
        'Booking ID': '${b['id']}',
        'Member': '${b['member']}',
        'Member ID': '${b['memberId']}',
        'Member phone': '${b['phone']}',
        'Date': '${b['date']}',
        'Time slot': '${b['slot']}',
        'Price': '\$${adminMoney(b['price'])}',
        'Payment': '${b['payment']}',
        'Receipt': '${b['receipt']}',
        'Booked on': '${b['created']}',
      },
      actions: [
        if (b['status'] == 'Confirmed')
          AdminPrimaryButton(
            label: 'Mark as Completed',
            icon: Icons.check_circle_outline,
            onPressed: () {
              Navigator.pop(context);
              _complete(b);
            },
          ),
        if (_isOpen(b))
          AdminPrimaryButton(
            label: 'Cancel Booking',
            icon: Icons.event_busy_outlined,
            outlined: true,
            danger: true,
            onPressed: () {
              Navigator.pop(context);
              _cancel(b);
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return AdminScaffold(
      eyebrow: '${_bookings.length} records',
      title: 'Manage Bookings',
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            AdminSearchField(
              hint: 'Search facility, member name or ID',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            FilterChipsRow(
              options: const [
                'All',
                'Pending',
                'Confirmed',
                'Completed',
                'Cancelled',
              ],
              selected: _filter,
              onSelected: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty) const AdminEmptyState(message: 'No bookings found'),
            for (final b in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminCard(
                  onTap: () => _details(b),
                  child: Row(
                    children: [
                      IconBox(iconForFacility('${b['facility']}'), dark: false),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${b['facility']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${b['date']} • ${b['slot']}',
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '${b['member']} (${b['memberId']})',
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
                          StatusChip('${b['status']}'),
                          const SizedBox(height: 6),
                          Text(
                            '\$${adminMoney(b['price'])}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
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