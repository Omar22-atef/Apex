import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/events_controller.dart';
import '../models/event_registration_model.dart';
import '../widgets/event_registration_card.dart';
import '../../profile/widgets/profile_app_bar_action.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  final EventsController _controller = EventsController.instance;
  RegistrationStatus? _selectedFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadMyRegistrations();
    });
  }

  Widget _buildFilterChip(String label, RegistrationStatus? status) {
    final isSelected = _selectedFilter == status;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.spaceSm),
      child: FilterChip(
        selected: isSelected,
        label: Text(label),
        labelStyle: AppTextStyles.labelMedium.copyWith(
          color: isSelected
              ? AppColors.midnightBlack
              : AppColors.onSurfaceVariant,
        ),
        backgroundColor: AppColors.surfaceMuted,
        selectedColor: AppColors.limeNeon,
        checkmarkColor: AppColors.midnightBlack,
        side: BorderSide(
          color: isSelected ? AppColors.limeNeon : AppColors.borderLight,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.pill),
        onSelected: (_) => setState(() => _selectedFilter = status),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.spaceSm,
      ),
      child: SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          children: [
            _buildFilterChip('All', null),
            _buildFilterChip('Registered', RegistrationStatus.registered),
            _buildFilterChip('Attended', RegistrationStatus.attended),
            _buildFilterChip('Cancelled', RegistrationStatus.cancelled),
          ],
        ),
      ),
    );
  }

  Widget _buildStateBody({
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter * 2),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: AppColors.textMuted),
            const SizedBox(height: AppSpacing.spaceMd),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.spaceLg),
              ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Events'), actions: const [
        ProfileAppBarAction(),
        SizedBox(width: AppSpacing.spaceXs),
      ]),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final registrations =
              _controller.getFilteredRegistrations(_selectedFilter);
          final isLoading = _controller.isLoadingRegistrations;
          final error = _controller.registrationsError;

          if (isLoading && _controller.myRegistrations.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (error != null && _controller.myRegistrations.isEmpty) {
            return RefreshIndicator(
              onRefresh: _controller.loadMyRegistrations,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 64),
                  _buildStateBody(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load event registrations',
                    message: error,
                    actionLabel: 'Retry',
                    onAction: _controller.loadMyRegistrations,
                  ),
                ],
              ),
            );
          }

          final totalItems =
              registrations.isEmpty ? 2 : registrations.length + 1;

          return RefreshIndicator(
            onRefresh: _controller.loadMyRegistrations,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildHeader();
                }

                if (registrations.isEmpty) {
                  return _buildStateBody(
                    icon: Icons.event_outlined,
                    title: 'No event registrations',
                    message: 'Your event registrations will appear here.',
                  );
                }

                final reg = registrations[index - 1];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.itemSpacing,
                  ),
                  child: EventRegistrationCard(
                    registration: reg,
                    isBusy: _controller.isSubmitting,
                    onCancel: reg.isCancellable
                        ? () => _showCancelDialog(reg)
                        : null,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showCancelDialog(EventRegistration reg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.large),
        title: const Text('Cancel Registration?'),
        content: Text(
          'Are you sure you want to cancel your registration for ${reg.eventTitle}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Registration'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final error = await _controller.cancelRegistration(
                reg.id,
                eventId: reg.eventId,
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    error ?? 'Registration cancelled successfully.',
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
            ),
            child: const Text('Cancel Registration'),
          ),
        ],
      ),
    );
  }
}
