import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../../features/booking/screens/facilities_screen.dart';
import '../../features/booking/screens/my_bookings_screen.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/events/screens/my_events_screen.dart';
import '../../features/guests/screens/guest_passes_hub_screen.dart';
import '../../features/subscriptions/screens/membership_plans_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};

  static const List<Widget> _pages = [
    FacilitiesScreen(),
    MyBookingsScreen(),
    EventsScreen(),
    MyEventsScreen(),
    GuestPassesHubScreen(),
    MembershipPlansScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: List<Widget>.generate(_pages.length, (index) {
          // Several tabs fetch data in initState. Mount them on first visit so
          // the initial screen does not start every request at once.
          return _visitedTabs.contains(index)
              ? _pages[index]
              : const SizedBox.shrink();
        }),
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        decoration: BoxDecoration(
          color: AppColors.midnightBlack,
          borderRadius: AppRadius.extraLarge,
          boxShadow: const [
            BoxShadow(
              color: AppColors.limeGlow,
              blurRadius: 18,
              spreadRadius: -8,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadius.extraLarge,
          child: Theme(
            data: Theme.of(context).copyWith(
              splashFactory: NoSplash.splashFactory,
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() {
                _visitedTabs.add(index);
                _currentIndex = index;
              }),
              type: BottomNavigationBarType.fixed,
              elevation: 0,
              backgroundColor: AppColors.midnightBlack,
              selectedItemColor: AppColors.limeNeon,
              unselectedItemColor: AppColors.pureWhite.withValues(alpha: 0.62),
              selectedFontSize: 10,
              unselectedFontSize: 10,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w500),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.sports_soccer_outlined),
                  activeIcon: Icon(Icons.sports_soccer),
                  label: 'Facilities',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bookmark_outline),
                  activeIcon: Icon(Icons.bookmark),
                  label: 'Bookings',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.event_outlined),
                  activeIcon: Icon(Icons.event),
                  label: 'Events',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.how_to_reg_outlined),
                  activeIcon: Icon(Icons.how_to_reg),
                  label: 'My Events',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.badge_outlined),
                  activeIcon: Icon(Icons.badge),
                  label: 'Guests',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.card_membership_outlined),
                  activeIcon: Icon(Icons.card_membership),
                  label: 'Membership',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}