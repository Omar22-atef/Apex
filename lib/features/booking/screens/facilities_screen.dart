import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../notifications/widgets/notification_bell_button.dart';
import '../controllers/facility_controller.dart';
import '../models/facility_model.dart';
import '../widgets/facility_card.dart';
import '../../profile/widgets/profile_app_bar_action.dart';

class FacilitiesScreen extends StatefulWidget {
  const FacilitiesScreen({super.key});

  @override
  State<FacilitiesScreen> createState() => _FacilitiesScreenState();
}

class _FacilitiesScreenState extends State<FacilitiesScreen> {
  final FacilityController _controller = FacilityController.instance;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadFacilities();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildHeader(ThemeData theme, int count) {
    final query = _controller.searchQuery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          child: Text(
            'Explore and book our premium club facilities',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),

        // Search field
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          child: TextField(
            controller: _searchController,
            onChanged: _controller.setSearchQuery,
            decoration: InputDecoration(
              hintText: 'Search facilities...',
              prefixIcon: const Icon(
                Icons.search,
                color: AppColors.textMuted,
              ),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        _controller.setSearchQuery('');
                      },
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),

        // Count subtitle
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          child: Text(
            '$count ${count == 1 ? 'Facility' : 'Facilities'} Available',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
      ],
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Facilities'),
        actions: const [
          NotificationBellButton(),
          ProfileAppBarAction(),
          SizedBox(width: AppSpacing.spaceXs),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final List<Facility> filtered = _controller.facilities;
          final isLoading = _controller.isLoading;
          final error = _controller.errorMessage;

          if (isLoading && filtered.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (error != null && filtered.isEmpty) {
            return RefreshIndicator(
              onRefresh: _controller.loadFacilities,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 64),
                  _buildStateBody(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load facilities',
                    message: error,
                    actionLabel: 'Retry',
                    onAction: _controller.loadFacilities,
                  ),
                ],
              ),
            );
          }

          final totalItems = filtered.isEmpty ? 2 : filtered.length + 1;

          return RefreshIndicator(
            onRefresh: _controller.loadFacilities,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildHeader(theme, filtered.length);
                }

                if (filtered.isEmpty) {
                  return _buildStateBody(
                    icon: Icons.search_off_rounded,
                    title: 'No facilities found',
                    message: _controller.searchQuery.isNotEmpty
                        ? 'Try adjusting your search query.'
                        : 'No active facilities are available right now.',
                  );
                }

                final facility = filtered[index - 1];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.itemSpacing,
                  ),
                  child: FacilityCard(
                    facility: facility,
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.facilityDetails,
                        arguments: facility,
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
