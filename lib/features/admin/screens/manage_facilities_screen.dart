import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/admin_data_service.dart';
import '../services/admin_service_base.dart';
import '../widgets/admin_async_widgets.dart';
import '../widgets/admin_common_widgets.dart';

class ManageFacilitiesScreen extends StatefulWidget {
  const ManageFacilitiesScreen({super.key});

  @override
  State<ManageFacilitiesScreen> createState() => _ManageFacilitiesScreenState();
}

class _ManageFacilitiesScreenState extends State<ManageFacilitiesScreen> {
  List<Map<String, dynamic>> _facilities = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await AdminDataService.facilities();
      if (!mounted) return;
      setState(() {
        _facilities = rows;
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

  bool _isFree(Map<String, dynamic> f) => ((f['price'] as num?) ?? 0) == 0;

  String _priceLabel(Map<String, dynamic> f) =>
      _isFree(f) ? 'Free' : '\$${adminMoney(f['price'])}';

  Future<void> _edit([Map<String, dynamic>? f]) async {
    final r = await showAdminFormSheet(
      context,
      title: f == null ? 'Add Facility' : 'Edit Facility',
      submitLabel: f == null ? 'Add Facility' : 'Save Changes',
      withImage: true,
      imageRequired: f == null,
      imageUrl: f?['imageUrl'] as String?,
      fields: [
        FormFieldSpec('name', 'Facility name', initial: '${f?['name'] ?? ''}'),
        FormFieldSpec(
          'description',
          'Description',
          initial: '${f?['description'] ?? ''}',
          maxLines: 3,
          required: false,
        ),
        FormFieldSpec(
          'free',
          'Free facility',
          hint: 'Members book it at no charge',
          initial: (f != null && _isFree(f)) ? 'true' : 'false',
          isSwitch: true,
          switchLocks: 'price',
        ),
        FormFieldSpec(
          'price',
          'Price per slot (\$)',
          initial: f == null ? '' : adminMoney(f['price']),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        FormFieldSpec(
          'opening',
          'Opening time',
          initial: '${f?['opening'] ?? '08:00'}',
          isTime: true,
        ),
        FormFieldSpec(
          'closing',
          'Closing time',
          initial: '${f?['closing'] ?? '22:00'}',
          isTime: true,
        ),
        FormFieldSpec(
          'slot',
          'Slot duration (minutes)',
          initial: '${f?['slot'] ?? 60}',
          keyboard: TextInputType.number,
        ),
      ],
    );
    if (r == null || !mounted) return;

    final done = await adminRun(context, () async {
      String? path;
      if (r.imageBytes != null) {
        path = await AdminDataService.uploadImage(
          bucket: AdminDataService.facilityBucket,
          bytes: r.imageBytes!,
          fileName: r.imageName ?? 'image.jpg',
        );
      }
      if (f == null) {
        await AdminDataService.createFacility(r.values, imagePath: path);
      } else {
        await AdminDataService.updateFacility(f['id'], r.values, imagePath: path);
      }
    }, success: f == null ? 'Facility added' : 'Facility updated');
    if (done) await _load();
  }

  Future<void> _setAvailable(Map<String, dynamic> f, bool value) async {
    final done = await adminRun(
      context,
          () => AdminDataService.setFacilityActive(f['id'], value),
      success: '${f['name']} ${value ? 'is open for booking' : 'is closed for booking'}',
    );
    if (done) await _load();
  }

  Future<void> _delete(Map<String, dynamic> f) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete facility?',
      message: '${f['name']} will be removed permanently. If it already has '
          'bookings or events, close it for booking instead.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (ok != true || !mounted) return;
    final done = await adminRun(
      context,
          () => AdminDataService.deleteFacility(f['id']),
      success: 'Facility deleted',
    );
    if (done) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final open = _facilities.where((f) => f['available'] == true).length;
    return AdminScaffold(
      eyebrow: '$open of ${_facilities.length} available',
      title: 'Manage Facilities',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text(
          'Add Facility',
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
            if (_facilities.isEmpty)
              const AdminEmptyState(message: 'No facilities yet'),
            for (final f in _facilities)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AdminImage(
                            url: f['imageUrl'] as String?,
                            fallbackIcon: iconForFacility('${f['name']}'),
                            lime: f['available'] == true,
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${f['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  '${f['opening']} - ${f['closing']} • '
                                      '${_priceLabel(f)} • ${f['slot']} min',
                                  style: const TextStyle(
                                    color: AppColors.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusChip(
                            f['available'] == true ? 'Available' : 'Maintenance',
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Switch(
                            value: f['available'] == true,
                            thumbColor: const WidgetStatePropertyAll(
                              AppColors.midnightBlack,
                            ),
                            activeTrackColor: AppColors.limeNeon,
                            inactiveTrackColor: AppColors.surfaceContainer,
                            trackOutlineColor:
                            const WidgetStatePropertyAll(Colors.transparent),
                            onChanged: (v) => _setAvailable(f, v),
                          ),
                          const Text(
                            'Open for booking',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () => _delete(f),
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: AppColors.error,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit',
                            onPressed: () => _edit(f),
                            icon: const Icon(Icons.edit_outlined, size: 20),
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