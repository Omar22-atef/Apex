import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

/// Round member photo; falls back to the initials.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.initials,
    this.imageUrl,
    this.size = 64,
  });

  final String initials;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.limeNeon,
        shape: BoxShape.circle,
        boxShadow: AppEffects.limeActiveGlow,
      ),
      child: imageUrl == null
          ? _buildInitials()
          : Image.network(
        imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildInitials(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.midnightBlack,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInitials() {
    return Center(
      child: Text(
        initials,
        style: AppTextStyles.headlineSmall.copyWith(
          color: AppColors.midnightBlack,
          fontSize: size * 0.32,
        ),
      ),
    );
  }
}