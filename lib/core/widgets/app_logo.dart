import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

enum AppLogoPart { full, mark, markNoDot, wordmark }

/// Apex logo. Assets are white masks, tinted with [color] at runtime.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.part = AppLogoPart.full,
    this.height = 24.0,
    this.color = AppColors.limeNeon,
  });

  final AppLogoPart part;
  final double height;
  final Color color;

  String get _asset => switch (part) {
    AppLogoPart.full => 'assets/images/apex_logo.png',
    AppLogoPart.mark => 'assets/images/apex_mark.png',
    AppLogoPart.markNoDot => 'assets/images/apex_a.png',
    AppLogoPart.wordmark => 'assets/images/apex_wordmark.png',
  };

 @override
Widget build(BuildContext context) {
  return SizedBox(
    height: height,
    child: Image.asset(
      _asset,
      height: height,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      fit: BoxFit.contain,
    ),
  );
}
}