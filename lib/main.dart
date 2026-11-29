
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'features/admin/screens/admin_dashboard_screen.dart';

const String supabaseUrl = 'https://coyqimoaxhivnsttgijk.supabase.co';
const String supabasePublishableKey = 'sb_publishable_N-o_rYzhcO9-2bXHouu4Hg_ZiRBIk4G';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  final supabase = Supabase.instance.client;

  final response = await supabase
      .from('membership_plans')
      .select();

  debugPrint('Membership Plans: $response');
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AdminDashboardScreen(),
    ),
  );
}
