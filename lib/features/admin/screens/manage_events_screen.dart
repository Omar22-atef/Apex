import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

const _months = [
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
];

class ManageEventsScreen extends StatefulWidget {
  const ManageEventsScreen({super.key});

  @override
  State<ManageEventsScreen> createState() => _ManageEventsScreenState();
}

class _ManageEventsScreenState extends State<ManageEventsScreen> {
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await AdminDataService.events();
      if (!mounted) return;
      setState(() {
        _events = rows;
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

  Future<void> _edit([Map<String, dynamic>? e]) async {
    // The event location is one of the club facilities.
    final List<String> names;
    try {
      final facilities = await AdminDataService.facilities();
      names = [
        for (final f in facilities)
          if (f['available'] == true || f['name'] == e?['location'])
            '${f['name']}',
      ];
    } catch (err) {
      if (mounted) showAdminSnack(context, AdminServiceException.from(err).message);
      return;
    }
    if (!mounted) return;
    if (names.isEmpty) {
      showAdminSnack(context, 'Add a facility first. Events take place at a facility.');
      return;
    }

    final r = await showAdminFormSheet(
      context,
      title: e == null ? 'Create Event' : 'Edit Event',
      submitLabel: e == null ? 'Create Event' : 'Save Changes',
      withImage: true,
      imageRequired: e == null,
      imageUrl: e?['imageUrl'] as String?,
      fields: [
        FormFieldSpec('title', 'Event title', initial: '${e?['title'] ?? ''}'),
        FormFieldSpec(
          'location',
          'Location (facility)',
          initial: '${e?['location'] ?? ''}',
          options: names,
        ),
        FormFieldSpec(
          'date',
          'Date',
          initial: '${e?['date'] ?? ''}',
          isDate: true,
        ),
        FormFieldSpec(
          'start',
          'Start time',
          initial: '${e?['start'] ?? '18:00'}',
          isTime: true,
        ),
        FormFieldSpec(
          'end',
          'End time',
          initial: '${e?['end'] ?? '20:00'}',
          isTime: true,
        ),
        FormFieldSpec(
          'capacity',
          'Capacity',
          initial: e == null ? '' : '${e['capacity']}',
          keyboard: TextInputType.number,
        ),
        FormFieldSpec(
          'description',
          'Description',
          initial: '${e?['description'] ?? ''}',
          maxLines: 3,
          required: false,
        ),
      ],
    );
    if (r == null || !mounted) return;

    final done = await adminRun(context, () async {
      String? path;
      if (r.imageBytes != null) {
        path = await AdminDataService.uploadImage(
          bucket: AdminDataService.eventBucket,
          bytes: r.imageBytes!,
          fileName: r.imageName ?? 'image.jpg',
        );
      }
      if (e == null) {
        await AdminDataService.createEvent(r.values, imagePath: path);
      } else {
        await AdminDataService.updateEvent(e['id'], r.values, imagePath: path);
      }
    }, success: e == null ? 'Event created and published' : 'Event updated');
    if (done) await _load();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete event?',
      message: '"${e['title']}" will be removed permanently. If members are '
          'already registered, cancel the event instead.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (ok != true || !mounted) return;
    final done = await adminRun(
      context,
          () => AdminDataService.deleteEvent(e['id']),
      success: 'Event deleted',
    );
    if (done) await _load();
  }

  Future<void> _setStatus(Map<String, dynamic> e, String status) async {
    if (status == 'cancelled') {
      final ok = await showConfirmDialog(
        context,
        title: 'Cancel event?',
        message: '"${e['title']}" will no longer accept registrations.',
        confirmLabel: 'Cancel event',
        danger: true,
      );
      if (ok != true || !mounted) return;
    }
    final done = await adminRun(
      context,
          () => AdminDataService.setEventStatus(e['id'], status),
      success: 'Event is now ${status == 'draft' ? 'a draft' : status}',
    );
    if (done) await _load();
  }

  List<PopupMenuEntry<String>> _statusMenu(String raw) {
    PopupMenuItem<String> item(String value, String label) =>
        PopupMenuItem(value: value, child: Text(label));
    switch (raw) {
      case 'published':
        return [
          item('draft', 'Move to draft'),
          item('completed', 'Mark as completed'),
          item('cancelled', 'Cancel event'),
        ];
      case 'draft':
        return [item('published', 'Publish')];
      default: // cancelled / completed
        return [item('published', 'Publish again'), item('draft', 'Move to draft')];
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      eyebrow: '${_events.length} events',
      title: 'Manage Events',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text(
          'New Event',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: AdminStateView(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            if (_events.isEmpty) const AdminEmptyState(message: 'No events yet'),
            for (final e in _events) _eventCard(e),
          ],
        ),
      ),
    );
  }

  /// Members registered for an event, with their member ID and phone.
  void _showRegistrants(Map<String, dynamic> e) {
    final list = (e['registrants'] as List).cast<Map<String, String>>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${e['title']}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                '${list.length} of ${e['capacity']} registered • '
                    '${e['date']} • ${e['start']} - ${e['end']}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const AdminEmptyState(message: 'Nobody has registered yet')
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final m = list[i];
                      final name = m['name'] ?? 'Member';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.midnightBlack,
                          child: Text(
                            name.isEmpty ? '?' : name[0].toUpperCase(),
                            style: const TextStyle(
                              color: AppColors.limeNeon,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${m['memberId']} • ${m['phone']}'),
                        trailing: Text(
                          '${m['since']}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eventCard(Map<String, dynamic> e) {
    final date = '${e['date']}';
    var monthIndex =
    date.length >= 7 ? (int.tryParse(date.substring(5, 7)) ?? 1) - 1 : 0;
    if (monthIndex < 0) monthIndex = 0;
    if (monthIndex > 11) monthIndex = 11;
    final day = date.length >= 10 ? date.substring(8, 10) : '--';
    final capacity = (e['capacity'] as num).toInt();
    final registered = (e['registered'] as num).toInt();
    final raw = '${e['statusRaw']}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.midnightBlack,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _months[monthIndex],
                        style: const TextStyle(
                          color: AppColors.limeNeon,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        day,
                        style: const TextStyle(
                          color: AppColors.pureWhite,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${e['title']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 14,
                            color: AppColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              '${e['location']} • ${e['start']} - ${e['end']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusChip('${e['status']}'),
                    if (raw == 'published' && registered >= capacity) ...[
                      const SizedBox(height: 4),
                      const StatusChip('Full', tone: ChipTone.warning),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: capacity == 0 ? 0 : (registered / capacity).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.surfaceContainer,
                color: AppColors.limeNeon,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _showRegistrants(e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Text(
                      '$registered / $capacity registered',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'View members',
                      style: TextStyle(
                        color: AppColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Change status',
                  onSelected: (v) => _setStatus(e, v),
                  itemBuilder: (_) => _statusMenu(raw),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.swap_horiz, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Status',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _delete(e),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Delete'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                ),
                TextButton.icon(
                  onPressed: () => _edit(e),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.midnightBlack,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}