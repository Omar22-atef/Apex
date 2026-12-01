
import 'package:flutter/material.dart';

import '../../auth/services/auth_controller.dart';
import '../screens/profile_screen.dart';
import 'member_avatar.dart';

class ProfileAppBarAction extends StatelessWidget {
  const ProfileAppBarAction({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthController.instance,
      builder: (context, _) {
        final auth = AuthController.instance;
        final member = auth.currentMember;

        if (member == null) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: IconButton(
            tooltip: 'My Profile',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProfileScreen(),
                ),
              );
            },
            icon: MemberAvatar(
              initials: member.initials,
              imageUrl: auth.avatarUrl,
              size: 36,
            ),
          ),
        );
      },
    );
  }
}
