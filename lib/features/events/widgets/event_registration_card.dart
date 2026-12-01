import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/event_registration_model.dart';

Color _regStatusColor(RegistrationStatus status) {
  switch (status) {
    case RegistrationStatus.registered:
      return AppColors.secondary;
    case RegistrationStatus.attended:
      return AppColors.onSurfaceVariant;
    case RegistrationStatus.cancelled:
      return AppColors.error;
  }
}

class EventRegistrationCard extends StatelessWidget {
  final EventRegistration registration;
  final VoidCallback? onCancel;
  final VoidCallback? onTap;
  final bool isBusy;

  const EventRegistrationCard({
    super.key,
    required this.registration,
    this.onCancel,
    this.onTap,
    this.isBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.large,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      registration.eventTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _RegStatusPill(status: registration.status),
                ],
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              const Divider(),
              const SizedBox(height: AppSpacing.spaceSm),

              _InfoRow(
                icon: Icons.calendar_today_outlined,
                text: AppFormatters.date(registration.eventDate),
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              _InfoRow(
                icon: Icons.access_time_outlined,
                text: registration.formattedTime,
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              _InfoRow(
                icon: Icons.location_on_outlined,
                text: registration.facilityName,
              ),
              const SizedBox(height: AppSpacing.spaceSm),

              Row(
                children: [
                  Text(
                    registration.referenceId,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Registered ${AppFormatters.date(registration.registrationDate)}',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),

              if (registration.isCancellable && onCancel != null) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isBusy ? null : onCancel,
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancel Registration'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RegStatusPill extends StatelessWidget {
  final RegistrationStatus status;
  const _RegStatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _regStatusColor(status);
    return Container(
      height: AppDimensions.statusPillHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceSm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppRadius.pill,
      ),
      alignment: Alignment.center,
      child: Text(
        status.label,
        style: AppTextStyles.labelMedium.copyWith(color: color),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: AppSpacing.spaceSm),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
