import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/facility_model.dart';

class FacilityCard extends StatelessWidget {
  final Facility facility;
  final VoidCallback onTap;

  const FacilityCard({
    super.key,
    required this.facility,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Facility image from Supabase Storage with graceful fallback
            Container(
              height: 150,
              width: double.infinity,
              color: AppColors.surfaceContainerHigh,
              child: facility.imageUrl != null
                  ? Image.network(
                      facility.imageUrl!,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        );
                      },
                      errorBuilder: (_, _, _) => const _ImageFallback(),
                    )
                  : const _ImageFallback(),
            ),

            Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Operating hours & availability row
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_outlined,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: AppSpacing.spaceXs),
                      Expanded(
                        child: Text(
                          facility.operatingHours,
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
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
                        facility.isAvailable ? 'Available' : 'Unavailable',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: facility.isAvailable
                              ? AppColors.secondary
                              : AppColors.error,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.spaceSm),

                  // Name
                  Text(
                    facility.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  if (facility.description != null &&
                      facility.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      facility.description!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  const SizedBox(height: AppSpacing.spaceSm),

                  // Price & slot duration row
                  Row(
                    children: [
                      Text(
                        '${AppFormatters.currency(facility.price)} / slot',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.midnightBlack,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        facility.slotDurationLabel,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.sports_tennis_outlined,
        size: 48,
        color: AppColors.onSurfaceVariant,
      ),
    );
  }
}
