import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/constants/app_constants.dart';

class GuestPassTicketCard extends StatefulWidget {
  const GuestPassTicketCard({
    super.key,
    required this.guestName,
    required this.visitDate,
    required this.qrData,
    required this.expiresAt,
    required this.remaining,
    required this.isExpired,
    required this.invitationCode,
    required this.sponsorName,
    required this.sponsorMembershipNumber,
  });

  final String guestName;
  final String visitDate;
  final String invitationCode;
  final String sponsorName;
  final String sponsorMembershipNumber;
  final String qrData;

  final DateTime expiresAt;

  // Retained for compatibility with existing call sites.
  // The live countdown is calculated directly from expiresAt.
  final Duration remaining;

  final bool isExpired;

  @override
  State<GuestPassTicketCard> createState() => _GuestPassTicketCardState();
}

class _GuestPassTicketCardState extends State<GuestPassTicketCard> {
  Timer? _countdownTimer;
  late Duration _remainingTime;

  @override
  void initState() {
    super.initState();

    _remainingTime = _calculateRemaining();
    _startCountdown();
  }

  @override
  void didUpdateWidget(covariant GuestPassTicketCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.expiresAt != widget.expiresAt ||
        oldWidget.isExpired != widget.isExpired) {
      _startCountdown();
    }
  }

  Duration _calculateRemaining() {
    if (widget.isExpired) {
      return Duration.zero;
    }

    final difference = widget.expiresAt.difference(DateTime.now());

    return difference.isNegative ? Duration.zero : difference;
  }

  void _startCountdown() {
    _countdownTimer?.cancel();

    _remainingTime = _calculateRemaining();

    if (_remainingTime == Duration.zero) {
      return;
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final updatedRemaining = _calculateRemaining();

      if (!mounted) return;

      setState(() {
        _remainingTime = updatedRemaining;
      });

      if (updatedRemaining == Duration.zero) {
        _countdownTimer?.cancel();
      }
    });
  }

  bool get _isExpired => widget.isExpired || _remainingTime == Duration.zero;

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');

    return '$hours:$minutes:$seconds';
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayGuestName = widget.guestName.trim().isEmpty
        ? 'Guest Name'
        : widget.guestName.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'LIVE INVITATION ARTIFACT',
                style: AppTextStyles.labelCaps.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: AppSpacing.spaceSm,
                    height: AppSpacing.spaceSm,
                    decoration: const BoxDecoration(
                      color: AppColors.limeNeon,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceXs),
                  Text(
                    '24-HOUR REUSABLE QR',
                    style: AppTextStyles.labelCaps.copyWith(
                      color: AppColors.secondaryFixedDim,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.itemSpacing),

        // Ticket Card
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceDark,
            borderRadius: AppRadius.large,
            border: Border.fromBorderSide(AppEffects.darkHairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Lime Accent Top Rail
              Container(
                height: AppSpacing.spaceSm,
                width: double.infinity,
                color: AppColors.limeNeon,
              ),

              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                child: Column(
                  children: [
                    // Pass Identity Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Apex PROTOCOL',
                                style: AppTextStyles.labelCaps.copyWith(
                                  color: AppColors.limeNeon,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'ONE-DAY GUEST PASS',
                                style: AppTextStyles.headlineSmall.copyWith(
                                  color: AppColors.pureWhite,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: AppSpacing.spaceXs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceDarkElevated,
                            borderRadius: AppRadius.pill,
                          ),
                          child: Text(
                            '24-HOUR VALIDITY',
                            style: AppTextStyles.labelCaps.copyWith(
                              fontSize: 10,
                              color: AppColors.limeNeon,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.spaceMd),

                    // Credentials Matrix
                    Row(
                      children: [
                        Expanded(
                          child: _CredentialBox(
                            header: 'AUTHORIZED GUEST',
                            value: displayGuestName,
                            footer: 'ID: ${widget.invitationCode}',
                            footerColor: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.itemSpacing),
                        Expanded(
                          child: _CredentialBox(
                            header: 'CLUB SPONSOR',
                            value: widget.sponsorName,
                            footer:
                                'MEMBER NO: ${widget.sponsorMembershipNumber}',
                            footerColor: AppColors.limeNeon,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.itemSpacing),

                    // Date Validity Row
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceDarkElevated.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: AppRadius.medium,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_available,
                            color: AppColors.limeNeon,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.spaceSm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'VALID ADMISSION DATE',
                                  style: AppTextStyles.labelCaps.copyWith(
                                    fontSize: 10,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                Text(
                                  widget.visitDate,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.pureWhite,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.spaceSm,
                              vertical: AppSpacing.spaceXs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.limeNeon.withValues(alpha: 0.12),
                              borderRadius: AppRadius.small,
                            ),
                            child: Text(
                              'ALL DAY',
                              style: AppTextStyles.labelCaps.copyWith(
                                color: AppColors.limeNeon,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.spaceMd),

                    // Perforated Cut Visual Divider
                    SizedBox(
                      height: AppSpacing.spaceXl,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.itemSpacing,
                            ),
                            child: CustomPaint(
                              size: const Size(double.infinity, 2),
                              painter: _DashedLinePainter(
                                color: AppColors.borderDarkHairline,
                              ),
                            ),
                          ),
                          Positioned(
                            left: -AppSpacing.spaceLg,
                            child: Container(
                              width: AppSpacing.spaceMd,
                              height: AppSpacing.spaceXl,
                              decoration: const BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.horizontal(
                                  right: Radius.circular(AppRadius.lg),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: -AppSpacing.spaceLg,
                            child: Container(
                              width: AppSpacing.spaceMd,
                              height: AppSpacing.spaceXl,
                              decoration: const BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(AppRadius.lg),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.spaceMd),

                    // QR Code Section
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.spaceMd),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: AppRadius.medium,
                      ),
                      child: Column(
                        children: [
                          // QR Code
                          Container(
                            padding: const EdgeInsets.all(
                              AppDimensions.qrContainerPadding,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: AppRadius.standard,
                            ),
                            child: SizedBox(
                              width: 176,
                              height: 176,
                              child: _isExpired
                                  ? const Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.timer_off_outlined,
                                            size: 42,
                                            color: Colors.red,
                                          ),
                                          SizedBox(height: 8),
                                          Text(
                                            'QR EXPIRED',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.red,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : QrImageView(
                                      data: widget.qrData,
                                      version: QrVersions.auto,
                                      size: 176,
                                      backgroundColor: Colors.white,
                                    ),
                            ),
                          ),

                          // Live Countdown - directly below QR
                          _buildCountdown(),

                          const SizedBox(height: AppSpacing.itemSpacing),

                          // QR Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.itemSpacing,
                              vertical: AppSpacing.spaceXs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: AppRadius.pill,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isExpired
                                      ? Icons.timer_off_outlined
                                      : Icons.verified_user,
                                  size: 16,
                                  color: _isExpired
                                      ? Colors.red
                                      : AppColors.secondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _isExpired
                                        ? 'Invitation Expired'
                                        : 'Reusable QR • Valid for 24 Hours',
                                    style: AppTextStyles.labelCaps.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.spaceMd),

                    // Footer ID Requirement Note
                    Text(
                      'Guest must present valid government photo ID matching this pass name at the reception turnstile.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelCaps.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                        color: AppColors.textMuted,
                      ),
                    ),

                    const SizedBox(height: AppSpacing.spaceXs),

                    // Expiration Information
                    Text(
                      _isExpired
                          ? 'This invitation has expired.'
                          : 'Expires in ${_formatDuration(_remainingTime)}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: _isExpired ? Colors.red : AppColors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCountdown() {
    final color = _isExpired ? Colors.red : Colors.green.shade700;

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.itemSpacing),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: _isExpired
            ? Colors.red.withValues(alpha: 0.08)
            : Colors.green.withValues(alpha: 0.08),
        borderRadius: AppRadius.medium,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _isExpired ? Icons.timer_off_outlined : Icons.timer_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            _isExpired
                ? 'QR CODE EXPIRED'
                : 'EXPIRES IN ${_formatDuration(_remainingTime)}',
            style: AppTextStyles.labelCaps.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CredentialBox extends StatelessWidget {
  const _CredentialBox({
    required this.header,
    required this.value,
    required this.footer,
    required this.footerColor,
  });

  final String header;
  final String value;
  final String footer;
  final Color footerColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.itemSpacing),
      decoration: BoxDecoration(
        color: AppColors.surfaceDarkElevated,
        borderRadius: AppRadius.medium,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            header,
            style: AppTextStyles.labelCaps.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.pureWhite,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            footer,
            style: AppTextStyles.labelCaps.copyWith(
              fontSize: 10,
              color: footerColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;

    const dashWidth = 6.0;
    const dashSpace = 4.0;

    double startX = 0;

    while (startX < size.width) {
      final endX = (startX + dashWidth).clamp(0.0, size.width);

      canvas.drawLine(
        Offset(startX, size.height / 2),
        Offset(endX, size.height / 2),
        paint,
      );

      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
