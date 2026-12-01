import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../models/guest_pass_model.dart';

class PassHistoryCard extends StatelessWidget {
  const PassHistoryCard({super.key, required this.record, this.onTap});

  final GuestPassRecord record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isUnavailable =
        record.status == GuestPassStatus.inactive || record.isExpired;
    return Material(
      color: AppColors.surfaceLight,
      borderRadius: AppRadius.medium,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.medium,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.medium,
            border: Border.fromBorderSide(AppEffects.lightHairline),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isUnavailable
                          ? AppColors.surfaceMuted
                          : AppColors.limeNeon.withValues(alpha: 0.20),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      record.initials,
                      style: AppTextStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isUnavailable
                            ? AppColors.onSurface
                            : AppColors.surfaceDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.itemSpacing),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.guestName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        Text(
                          record.subtitle,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontSize: 12,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: AppSpacing.spaceSm),
                  _StatusBadge(
                    status: record.status,
                    isExpired: record.isExpired,
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: AppSpacing.spaceXs),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.itemSpacing),
              const Divider(color: AppColors.surfaceContainer, height: 1),
              const SizedBox(height: AppSpacing.spaceSm),
              Row(
                children: [
                  const Icon(
                    Icons.qr_code_2,
                    size: 16,
                    color: AppColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Pass Code: ${record.passCode}',
                    style: AppTextStyles.labelCaps.copyWith(
                      fontSize: 11,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.isExpired});

  final GuestPassStatus status;
  final bool isExpired;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color backgroundColor;
    final Color textColor;

    if (status == GuestPassStatus.inactive) {
      label = 'Inactive';
      backgroundColor = AppColors.surfaceMuted;
      textColor = AppColors.onSurfaceVariant;
    } else if (isExpired) {
      label = 'Expired';
      backgroundColor = AppColors.surfaceMuted;
      textColor = AppColors.onSurfaceVariant;
    } else {
      label = 'Active';
      backgroundColor = AppColors.limeNeon.withValues(alpha: 0.20);
      textColor = AppColors.onSurface;
    }

    return Container(
      height: AppDimensions.statusPillHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppRadius.pill,
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTextStyles.labelCaps.copyWith(color: textColor),
      ),
    );
  }
}
