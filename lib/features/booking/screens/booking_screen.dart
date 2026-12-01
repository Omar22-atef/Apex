import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_formatters.dart';
import '../../payments/models/payment_request_model.dart';
import '../controllers/booking_controller.dart';
import '../models/booking_model.dart';
import '../models/facility_model.dart';

class BookingScreen extends StatefulWidget {
  final Facility facility;

  const BookingScreen({super.key, required this.facility});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final BookingController _controller = BookingController.instance;

  late DateTime _selectedDate;
  FacilityTimeSlot? _selectedSlot;

  @override
  void initState() {
    super.initState();
    _selectedDate = _today();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadBookedSlots(
        facility: widget.facility,
        date: _selectedDate,
      );
    });
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _onDateSelected(DateTime date) {
    if (date == _selectedDate) return;
    setState(() {
      _selectedDate = date;
      _selectedSlot = null;
    });
    _controller.loadBookedSlots(
      facility: widget.facility,
      date: date,
    );
  }

  /// Preserves the existing Payment handoff without modifying Payment files.
  /// `BookingController.createBooking` is implemented and ready for the
  /// Payment module's future Supabase integration contract.
  void _proceedToPayment() {
    final slot = _selectedSlot;
    if (slot == null || !slot.isAvailable) return;

    final request = PaymentRequest.booking(
      BookingDraft(
        facility: widget.facility,
        date: _selectedDate,
        timeSlot: slot.label,
      ),
    );

    Navigator.pushNamed(context, AppRoutes.payment, arguments: request).then(
      (_) {
        if (!mounted) return;
        setState(() => _selectedSlot = null);
        _controller.loadBookedSlots(
          facility: widget.facility,
          date: _selectedDate,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Book Facility')),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final slots = _controller.buildTimeSlots(
            facility: widget.facility,
            date: _selectedDate,
          );

          return RefreshIndicator(
            onRefresh: () => _controller.loadBookedSlots(
              facility: widget.facility,
              date: _selectedDate,
            ),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.gutter,
                AppSpacing.gutter,
                AppSpacing.space2xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Facility summary card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.cardPadding),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerHigh,
                              borderRadius: AppRadius.medium,
                            ),
                            child: widget.facility.imageUrl != null
                                ? Image.network(
                                    widget.facility.imageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.sports_tennis_outlined,
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  )
                                : const Icon(
                                    Icons.sports_tennis_outlined,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                          ),
                          const SizedBox(width: AppSpacing.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.facility.name,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${AppFormatters.currency(widget.facility.price)} / slot • ${widget.facility.slotDurationLabel}',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.spaceLg),

                  // Date selection
                  Text(
                    'Select Date',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),

                  SizedBox(
                    height: 80,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: 14,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.spaceSm),
                      itemBuilder: (context, index) {
                        final date = _today().add(Duration(days: index));
                        final isSelected = date == _selectedDate;
                        const dayNames = [
                          'Mon',
                          'Tue',
                          'Wed',
                          'Thu',
                          'Fri',
                          'Sat',
                          'Sun',
                        ];
                        final dayName = dayNames[date.weekday - 1];

                        return GestureDetector(
                          onTap: () => _onDateSelected(date),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 60,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.midnightBlack
                                  : AppColors.surfaceMuted,
                              borderRadius: AppRadius.medium,
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.midnightBlack
                                    : AppColors.borderLight,
                              ),
                              boxShadow:
                                  isSelected ? AppEffects.limeActiveGlow : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  dayName,
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: isSelected
                                        ? AppColors.limeNeon
                                        : AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${date.day}',
                                  style: AppTextStyles.headlineSmall.copyWith(
                                    color: isSelected
                                        ? AppColors.pureWhite
                                        : AppColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: AppSpacing.spaceLg),

                  // Time slots
                  Row(
                    children: [
                      Text(
                        'Select Time Slot',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (_controller.isLoadingSlots)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),

                  if (_controller.slotsError != null)
                    Card(
                      color: AppColors.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.spaceSm),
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
                                _controller.slotsError!,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.onErrorContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _controller.loadBookedSlots(
                                facility: widget.facility,
                                date: _selectedDate,
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (slots.isEmpty)
                    Text(
                      'No time slots available for this facility.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.spaceSm,
                      runSpacing: AppSpacing.spaceSm,
                      children: slots.map((slot) {
                        final available =
                            slot.isAvailable && !_controller.isLoadingSlots;
                        final isSelected =
                            _selectedSlot?.startTime == slot.startTime;

                        return GestureDetector(
                          onTap: available
                              ? () => setState(() => _selectedSlot = slot)
                              : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.spaceMd,
                              vertical: AppSpacing.spaceSm + 2,
                            ),
                            decoration: BoxDecoration(
                              color: !available
                                  ? AppColors.disabledBackground
                                  : isSelected
                                      ? AppColors.midnightBlack
                                      : AppColors.pureWhite,
                              borderRadius: AppRadius.medium,
                              border: Border.all(
                                color: !available
                                    ? AppColors.borderLight
                                    : isSelected
                                        ? AppColors.midnightBlack
                                        : AppColors.borderLight,
                              ),
                              boxShadow:
                                  isSelected ? AppEffects.limeActiveGlow : null,
                            ),
                            child: Text(
                              slot.label,
                              style: AppTextStyles.labelMedium.copyWith(
                                color: !available
                                    ? AppColors.disabledForeground
                                    : isSelected
                                        ? AppColors.limeNeon
                                        : AppColors.onSurface,
                                decoration: !slot.isAvailable
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: AppSpacing.spaceLg),

                  // Booking summary
                  if (_selectedSlot case final slot?) ...[
                    Text(
                      'Booking Summary',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.cardPadding),
                        child: Column(
                          children: [
                            _SummaryRow(
                              label: 'Facility',
                              value: widget.facility.name,
                            ),
                            _SummaryRow(
                              label: 'Date',
                              value: AppFormatters.date(_selectedDate),
                            ),
                            _SummaryRow(
                              label: 'Time',
                              value: slot.label,
                            ),
                            _SummaryRow(
                              label: 'Duration',
                              value: widget.facility.slotDurationLabel,
                            ),
                            const Divider(),
                            _SummaryRow(
                              label: 'Total Price',
                              value: AppFormatters.currency(
                                widget.facility.price,
                              ),
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.spaceLg),
                ],
              ),
            ),
          );
        },
      ),

      // Confirm / Continue to Payment button
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: ElevatedButton(
            onPressed: _selectedSlot != null ? _proceedToPayment : null,
            child: Text(
              _selectedSlot != null
                  ? 'Continue to Payment • ${AppFormatters.currency(widget.facility.price)}'
                  : 'Select a Time Slot',
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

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
          Text(
            value,
            style: bold
                ? AppTextStyles.labelLarge.copyWith(
                    color: AppColors.midnightBlack,
                  )
                : AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.onSurface,
                  ),
          ),
        ],
      ),
    );
  }
}
