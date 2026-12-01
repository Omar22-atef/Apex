import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../controllers/events_controller.dart';
import '../models/event_model.dart';
import '../widgets/event_card.dart';
import '../../profile/widgets/profile_app_bar_action.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final EventsController _controller = EventsController.instance;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadPublishedEvents();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildHeader(int count) {
    final query = _controller.searchQuery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          child: TextField(
            controller: _searchController,
            onChanged: _controller.setSearchQuery,
            decoration: InputDecoration(
              hintText: 'Search events...',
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

        // Subtitle
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutter,
          ),
          child: Text(
            '$count ${count == 1 ? 'Event' : 'Events'} Scheduled',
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
    return Scaffold(
      appBar: AppBar(title: const Text('Club Events'), actions: const [
     ProfileAppBarAction(),
     SizedBox(width: AppSpacing.spaceXs),
    ],
    ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final List<ClubEvent> filtered = _controller.events;
          final isLoading = _controller.isLoadingEvents;
          final error = _controller.eventsError;

          if (isLoading && filtered.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (error != null && filtered.isEmpty) {
            return RefreshIndicator(
              onRefresh: _controller.loadPublishedEvents,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 64),
                  _buildStateBody(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load events',
                    message: error,
                    actionLabel: 'Retry',
                    onAction: _controller.loadPublishedEvents,
                  ),
                ],
              ),
            );
          }

          final totalItems = filtered.isEmpty ? 2 : filtered.length + 1;

          return RefreshIndicator(
            onRefresh: _controller.loadPublishedEvents,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildHeader(filtered.length);
                }

                if (filtered.isEmpty) {
                  return _buildStateBody(
                    icon: Icons.event_busy_outlined,
                    title: 'No events found',
                    message: _controller.searchQuery.isNotEmpty
                        ? 'Try adjusting your search query.'
                        : 'No upcoming published events are scheduled right now.',
                  );
                }

                final event = filtered[index - 1];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.itemSpacing,
                  ),
                  child: EventCard(
                    event: event,
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.eventDetails,
                        arguments: event,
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
