import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_formatters.dart';
import '../controllers/booking_controller.dart';
import '../models/booking_model.dart';
import '../widgets/booking_card.dart';
import '../../profile/widgets/profile_app_bar_action.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final BookingController _controller = BookingController.instance;
  BookingStatus? _selectedFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadMyBookings();
    });
  }

  Widget _buildFilterChip(String label, BookingStatus? status) {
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
            _buildFilterChip('Pending', BookingStatus.pending),
            _buildFilterChip('Confirmed', BookingStatus.confirmed),
            _buildFilterChip('Completed', BookingStatus.completed),
            _buildFilterChip('Cancelled', BookingStatus.cancelled),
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
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: const [
          ProfileAppBarAction(),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final bookings = _controller.getFilteredBookings(_selectedFilter);
          final isLoading = _controller.isLoadingBookings;
          final error = _controller.bookingsError;

          if (isLoading && _controller.myBookings.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (error != null && _controller.myBookings.isEmpty) {
            return RefreshIndicator(
              onRefresh: _controller.loadMyBookings,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 64),
                  _buildStateBody(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load bookings',
                    message: error,
                    actionLabel: 'Retry',
                    onAction: _controller.loadMyBookings,
                  ),
                ],
              ),
            );
          }

          final totalItems = bookings.isEmpty ? 2 : bookings.length + 1;

          return RefreshIndicator(
            onRefresh: _controller.loadMyBookings,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildHeader();
                }

                if (bookings.isEmpty) {
                  return _buildStateBody(
                    icon: Icons.calendar_today_outlined,
                    title: 'No bookings found',
                    message: 'Your bookings will appear here.',
                  );
                }

                final booking = bookings[index - 1];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.itemSpacing,
                  ),
                  child: BookingCard(
                    booking: booking,
                    isBusy: _controller.isSubmitting,
                    onCancel: booking.isCancellable
                        ? () => _showCancelDialog(booking)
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

  void _showCancelDialog(Booking booking) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.large),
        title: const Text('Cancel Booking?'),
        content: Text(
          'Are you sure you want to cancel your booking for ${booking.facilityName} on ${AppFormatters.date(booking.bookingDate)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final error = await _controller.cancelBooking(booking);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    error ?? 'Booking cancelled successfully.',
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
            ),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
  }
}
