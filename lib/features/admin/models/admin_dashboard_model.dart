/// Everything the admin dashboard shows, built from real Supabase data
/// by `AdminDataService.dashboard()`.
///
/// Rules:
/// - totalMembers   : profiles with role = 'member'
/// - activeMembers  : account is active AND has a subscription valid today
/// - expiredMembers : account is active AND no valid subscription
/// - totalBookings  : all rows of `bookings`
/// - totalPayments  : sum of `payments.amount` where status = 'paid'
class AdminDashboardData {
  const AdminDashboardData({
    required this.totalMembers,
    required this.activeMembers,
    required this.expiredMembers,
    required this.newMembersThisMonth,
    required this.totalBookings,
    required this.bookingsToday,
    required this.totalPayments,
    required this.paymentsThisMonth,
    required this.revenueLabels,
    required this.revenueValues,
    required this.bookingLabels,
    required this.bookingValues,
    required this.planDistribution,
    required this.activity,
  });

  final int totalMembers;
  final int activeMembers;
  final int expiredMembers;
  final int newMembersThisMonth;
  final int totalBookings;
  final int bookingsToday;
  final double totalPayments;
  final double paymentsThisMonth;

  /// Revenue chart: last 6 months (label + paid amount).
  final List<String> revenueLabels;
  final List<double> revenueValues;

  /// Bookings chart: Mon..Sun of the current week (not cancelled).
  final List<String> bookingLabels;
  final List<double> bookingValues;

  /// Donut chart: plan name -> number of currently valid subscriptions.
  final Map<String, double> planDistribution;

  /// Recent activity rows: {title, sub, tag}  (tag = PAID | BOOKING).
  final List<Map<String, String>> activity;

  double get activeRate =>
      totalMembers == 0 ? 0 : activeMembers / totalMembers * 100;
}