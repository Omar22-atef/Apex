import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_formatters.dart';
import '../controllers/facility_controller.dart';
import '../models/facility_model.dart';

class FacilityDetailsScreen extends StatefulWidget {
  final Facility facility;

  const FacilityDetailsScreen({super.key, required this.facility});

  @override
  State<FacilityDetailsScreen> createState() => _FacilityDetailsScreenState();
}

class _FacilityDetailsScreenState extends State<FacilityDetailsScreen> {
  final FacilityController _controller = FacilityController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadFacilityDetails(widget.facility.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final selected = _controller.selectedFacility;
        final facility = (selected != null && selected.id == widget.facility.id)
            ? selected
            : widget.facility;

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () => _controller.loadFacilityDetails(facility.id),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // Banner image
                SliverAppBar(
                  expandedHeight: 220,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      color: AppColors.surfaceContainerHigh,
                      child: facility.imageUrl != null
                          ? Image.network(
                              facility.imageUrl!,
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

                        // Name
                        Text(
                          facility.name,
                          style: theme.textTheme.headlineMedium,
                        ),

                        const SizedBox(height: AppSpacing.spaceSm),

                        // Availability
                        Row(
                          children: [
                            Container(
                              width: AppDimensions.statusDotSize,
                              height: AppDimensions.statusDotSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: facility.isAvailable
                                    ? AppColors.secondary
                                    : AppColors.error,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.spaceXs),
                            Text(
                              facility.isAvailable
                                  ? 'Currently Available'
                                  : 'Currently Unavailable',
                              style: AppTextStyles.labelLarge.copyWith(
                                color: facility.isAvailable
                                    ? AppColors.secondary
                                    : AppColors.error,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.spaceLg),

                        // Description
                        Text(
                          'Description',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),
                        Text(
                          (facility.description != null &&
                                  facility.description!.trim().isNotEmpty)
                              ? facility.description!
                              : 'No description provided for this facility.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),

                        const SizedBox(height: AppSpacing.spaceLg),

                        // Facility DB info tiles
                        _InfoTile(
                          icon: Icons.schedule_outlined,
                          label: 'Operating Hours',
                          value: facility.operatingHours,
                        ),
                        _InfoTile(
                          icon: Icons.attach_money_outlined,
                          label: 'Price',
                          value:
                              '${AppFormatters.currency(facility.price)} / slot',
                        ),
                        _InfoTile(
                          icon: Icons.timer_outlined,
                          label: 'Slot Duration',
                          value: facility.slotDurationLabel,
                        ),

                        const SizedBox(height: AppSpacing.space2xl),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Book now button
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              child: ElevatedButton(
                onPressed: facility.isAvailable
                    ? () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.bookFacility,
                          arguments: facility,
                        );
                      }
                    : null,
                child: Text(
                  facility.isAvailable ? 'Book Now' : 'Currently Unavailable',
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BannerFallback extends StatelessWidget {
  const _BannerFallback();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.sports_tennis_outlined,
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
