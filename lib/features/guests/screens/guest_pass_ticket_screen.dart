import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../models/guest_pass_model.dart';
import '../widgets/guest_pass_ticket_card.dart';

import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';

import '../services/guest_pass_pdf_service.dart';

class GuestPassTicketScreen extends StatefulWidget {
  const GuestPassTicketScreen({
    super.key,
    required this.record,
    this.isNewlyIssued = false,
  });

  final GuestPassRecord record;
  final bool isNewlyIssued;

  @override
  State<GuestPassTicketScreen> createState() => _GuestPassTicketScreenState();
}

class _GuestPassTicketScreenState extends State<GuestPassTicketScreen> {
  bool _isCopied = false;
  bool _isBusy = false;
  Timer? _copyResetTimer;
  Timer? _countdownTimer;
  String _sponsorName = 'Club Member';
  String _sponsorMembershipNumber = 'Unavailable';
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadSponsorProfile();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  Duration get _remainingDuration {
    final remaining = widget.record.expiresAt.difference(DateTime.now());

    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  void dispose() {
    _copyResetTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  String get _pdfFileName {
    final safeCode = widget.record.passCode.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '',
    );

    return 'SmartClub_GuestPass_$safeCode.pdf';
  }

  Future<void> _handleCopyLink() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.record.qrToken));

      if (!mounted) return;

      _copyResetTimer?.cancel();

      setState(() => _isCopied = true);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guest QR token copied successfully.')),
      );

      _copyResetTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _isCopied = false);
        }
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not copy token: $error')));
    }
  }

  Future<void> _handleSharePass() async {
  if (_isBusy) return;

  setState(() => _isBusy = true);

  try {
    final record = widget.record;

    // Get the share position before the async operation.
    final renderObject = context.findRenderObject();

    final Rect? shareOrigin =
        renderObject is RenderBox && renderObject.hasSize
            ? renderObject.localToGlobal(Offset.zero) & renderObject.size
            : null;

    final pdfBytes = await GuestPassPdfService.generate(record);

    await SharePlus.instance.share(
      ShareParams(
        title: 'Apex Guest Invitation',
        text:
            'Guest invitation for ${record.guestName}. '
            'Visit date: ${record.visitDate}. '
            'The attached PDF contains the reusable QR pass.',
        files: [XFile.fromData(pdfBytes, mimeType: 'application/pdf')],
        fileNameOverrides: [_pdfFileName],
        sharePositionOrigin: shareOrigin,
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not share guest pass: $error')),
    );
  } finally {
    if (mounted) {
      setState(() => _isBusy = false);
    }
  }
}

  Future<void> _handleDownloadPdf() async {
    if (_isBusy) return;

    setState(() => _isBusy = true);

    try {
      final pdfBytes = await GuestPassPdfService.generate(widget.record);

      await Printing.layoutPdf(onLayout: (_) async => pdfBytes);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not generate PDF: $error')));
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _loadSponsorProfile() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        throw Exception('No authenticated user found.');
      }

      final profile = await client
          .from('profiles')
          .select('full_name, membership_number')
          .eq('id', user.id)
          .maybeSingle();

      if (profile == null) {
        throw Exception('Member profile not found.');
      }

      if (!mounted) return;

      setState(() {
        _sponsorName =
            (profile['full_name'] as String?)?.trim().isNotEmpty == true
            ? (profile['full_name'] as String).trim()
            : 'Club Member';

        _sponsorMembershipNumber =
            (profile['membership_number'] as String?)?.trim().isNotEmpty == true
            ? (profile['membership_number'] as String).trim()
            : 'Unavailable';

        _isLoadingProfile = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _sponsorName = 'Club Member';
        _sponsorMembershipNumber = 'Unavailable';
        _isLoadingProfile = false;
      });

      debugPrint('Error loading sponsor profile: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.92),
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.spaceSm),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              minimumSize: const Size(
                AppDimensions.minimumTouchTarget,
                AppDimensions.minimumTouchTarget,
              ),
            ),
            icon: const Icon(
              Icons.arrow_back,
              color: AppColors.onSurface,
              size: 24,
            ),
          ),
        ),
        title: Text(
          'Pass Details',
          style: AppTextStyles.headlineSmall.copyWith(
            color: AppColors.onSurface,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.marginMobile,
            AppSpacing.spaceSm,
            AppSpacing.marginMobile,
            AppSpacing.space2xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isNewlyIssued) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceMd,
                    vertical: AppSpacing.itemSpacing,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.limeNeon.withValues(alpha: 0.22),
                    borderRadius: AppRadius.medium,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 20,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          'Invitation generated. Share this QR pass with ${record.guestName}.',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
              ],

              // 1. Dynamic QR Pass Ticket Card
              if (_isLoadingProfile)
                const Padding(
                  padding: EdgeInsets.all(32),
    child: Center(
      child: CircularProgressIndicator(),
    ),
                )
              else
                GuestPassTicketCard(
                  guestName: record.guestName,
                  visitDate: record.visitDate,
                  invitationCode: record.passCode,
                  sponsorName: _sponsorName,
                  sponsorMembershipNumber: _sponsorMembershipNumber,


                  // New QR validity properties
                  qrData: record.qrToken,
                  expiresAt: record.expiresAt,
                  remaining: _remainingDuration,
                  isExpired: record.isExpired,
                ),
              const SizedBox(height: AppSpacing.spaceMd),

              // 2. Authorized Zones & Guest Contact Summary Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: AppRadius.medium,
                  border: Border.fromBorderSide(AppEffects.lightHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AUTHORIZED ZONES & CONTACT',
                      style: AppTextStyles.labelCaps.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Row(
                      children: [
                        const Icon(
                          Icons.phone_outlined,
                          size: 16,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            record.phoneNumber,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Row(
                      children: [
                        const Icon(
                          Icons.email_outlined,
                          size: 16,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            record.email,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.itemSpacing),
                    Wrap(
                      spacing: AppSpacing.spaceSm,
                      runSpacing: AppSpacing.spaceSm,
                      children: record.clearedZones.map((zone) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: AppRadius.pill,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check,
                                size: 14,
                                color: AppColors.secondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                zone,
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionSpacing),

              // 3. Primary & Secondary Share Actions
              Container(
                height: AppDimensions.primaryButtonHeight,
                decoration: BoxDecoration(
                  borderRadius: AppRadius.pill,
                  boxShadow: AppEffects.limeActiveGlow,
                ),
                child: ElevatedButton.icon(
                  onPressed: _isBusy ? null : _handleSharePass,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.limeNeon,
                    foregroundColor: AppColors.surfaceDark,
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.pill),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.share, size: 20),
                  label: Text(
                    'SHARE GUEST PASS',
                    style: AppTextStyles.labelLarge.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.surfaceDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.itemSpacing),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: AppDimensions.inputHeight,
                      child: ElevatedButton.icon(
                        onPressed: _isBusy ? null : _handleCopyLink,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.surfaceDark,
                          foregroundColor: AppColors.pureWhite,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.itemSpacing,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.medium,
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.content_copy, size: 18),
                        label: Text(
                          _isCopied ? 'Copied!' : 'Copy QR Token',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.pureWhite,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.itemSpacing),
                  Expanded(
                    child: SizedBox(
                      height: AppDimensions.inputHeight,
                      child: ElevatedButton.icon(
                        onPressed: _isBusy ? null : _handleDownloadPdf,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.surfaceLight,
                          foregroundColor: AppColors.onSurface,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.itemSpacing,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.medium,
                            side: AppEffects.lightHairline,
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.download, size: 18),
                        label: Text(
                          'Download PDF',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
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
