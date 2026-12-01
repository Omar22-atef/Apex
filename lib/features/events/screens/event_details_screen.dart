import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_formatters.dart';
import '../controllers/events_controller.dart';
import '../models/event_model.dart';

class EventDetailsScreen extends StatefulWidget {
  final ClubEvent event;

  const EventDetailsScreen({super.key, required this.event});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  final EventsController _controller = EventsController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadEventDetails(widget.event.id);
    });
  }

  Future<void> _register(ClubEvent event) async {
    final error = await _controller.registerForEvent(event.id);
    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }

    final updated = _controller.selectedEvent ?? event;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.large),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: AppColors.secondary),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            const Expanded(child: Text('Registration Confirmed!')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You have successfully registered for this event.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            _DetailRow(label: 'Event', value: updated.title),
            _DetailRow(
              label: 'Date',
              value: AppFormatters.date(updated.eventDate),
            ),
            _DetailRow(label: 'Time', value: updated.formattedTime),
            _DetailRow(label: 'Location', value: updated.facilityName),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushReplacementNamed(context, AppRoutes.myEvents);
            },
            child: const Text('View My Events'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _confirmCancelRegistration(ClubEvent event) {
    final regId = event.myRegistrationId;
    if (regId == null) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.large),
        title: const Text('Cancel Registration?'),
        content: Text(
          'Are you sure you want to cancel your registration for ${event.title}?',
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
                regId,
                eventId: event.id,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final selected = _controller.selectedEvent;
        final event = (selected != null && selected.id == widget.event.id)
            ? selected
            : widget.event;
        final isBusy = _controller.isSubmitting;

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () => _controller.loadEventDetails(event.id),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  expandedHeight: 220,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      color: AppColors.surfaceContainerHigh,
                      child: event.imageUrl != null
                          ? Image.network(
                              event.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const _BannerFallback(),
                            )
                          : const _BannerFallback(),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.gutter),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_controller.isLoadingDetails)
                          const Padding(
                            padding: EdgeInsets.only(bottom: AppSpacing.spaceSm),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),

                        if (_controller.detailsError != null)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.spaceMd,
                            ),
                            child: Card(
                              color: AppColors.errorContainer,
                              child: Padding(
                                padding: const EdgeInsets.all(
                                  AppSpacing.spaceSm,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline,
                                      color: AppColors.error,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.spaceSm),
                                    Expanded(
                                      child: Text(
                                        _controller.detailsError!,
                                        style: AppTextStyles.bodyMedium.copyWith(
                                          color: AppColors.onErrorContainer,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // Title & status badge
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                event.title,
                                style: theme.textTheme.headlineMedium,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.spaceSm,
                                vertical: AppSpacing.spaceXs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryContainer,
                                borderRadius: AppRadius.small,
                              ),
                              child: Text(
                                event.statusLabel,
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.spaceLg),

                        // Info tiles
                        _InfoTile(
                          icon: Icons.calendar_today_outlined,
                          label: 'Date',
                          value: AppFormatters.date(event.eventDate),
                        ),
                        _InfoTile(
                          icon: Icons.access_time_outlined,
                          label: 'Time',
                          value: event.formattedTime,
                        ),
                        _InfoTile(
                          icon: Icons.location_on_outlined,
                          label: 'Location',
                          value: event.facilityName,
                        ),

                        const SizedBox(height: AppSpacing.spaceLg),

                        // Description
                        Text(
                          'About This Event',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),
                        Text(
                          (event.description != null &&
                                  event.description!.trim().isNotEmpty)
                              ? event.description!
                              : 'No description provided for this event.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),

                        const SizedBox(height: AppSpacing.spaceLg),

                        // Capacity section
                        Text(
                          'Capacity & Registration',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),

                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(
                              AppSpacing.cardPadding,
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _CapStat(
                                      label: 'Max Capacity',
                                      value: '${event.capacity}',
                                    ),
                                    _CapStat(
                                      label: 'Registered',
                                      value: '${event.registeredCount}',
                                    ),
                                    _CapStat(
                                      label: 'Remaining',
                                      value: '${event.remainingSeats}',
                                      highlight: event.remainingSeats <= 5,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.spaceSm),
                                ClipRRect(
                                  borderRadius: AppRadius.pill,
                                  child: LinearProgressIndicator(
                                    value: event.capacity > 0
                                        ? (event.registeredCount /
                                                event.capacity)
                                            .clamp(0.0, 1.0)
                                        : 0.0,
                                    minHeight: 8,
                                    backgroundColor:
                                        AppColors.surfaceContainerHigh,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      event.isFull
                                          ? AppColors.error
                                          : AppColors.limeNeon,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.space2xl),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Registration action button
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: _buildActionButton(event, isBusy),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionButton(ClubEvent event, bool isBusy) {
    if (event.isRegistered) {
      if (event.hasStarted) {
        return const ElevatedButton(
          onPressed: null,
          child: Text('Event Already Started'),
        );
      }
      return OutlinedButton(
        onPressed: isBusy ? null : () => _confirmCancelRegistration(event),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size(0, 56),
        ),
        child: isBusy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Cancel Registration'),
      );
    }

    final disabled = event.hasStarted || event.isFull || isBusy;
    final label = event.hasStarted
        ? 'Registration Closed'
        : event.isFull
            ? 'Event Full'
            : 'Register for Event';

    return ElevatedButton(
      onPressed: disabled ? null : () => _register(event),
      child: isBusy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}

class _BannerFallback extends StatelessWidget {
  const _BannerFallback();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.event_outlined,
        size: 80,
        color: AppColors.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: AppRadius.medium,
            ),
            child: Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.spaceMd),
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
                Text(
                  value,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CapStat extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _CapStat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyles.headlineMedium.copyWith(
            color: highlight ? AppColors.error : AppColors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textMuted,
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.onSurface,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
