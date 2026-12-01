import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_logo.dart';
import '../../home/screens/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const double _logoHeight = 48;

  // Measured from apex_mark.png (300x144) – position/size of the dot
  static const double _markAspect = 300 / 144;
  static const double _dotCx = 0.5217; // center X as fraction of mark width
  static const double _dotCy = 0.6701; // center Y as fraction of mark height
  static const double _dotW = 0.19; // width as fraction of mark width
  static const double _dotH = 0.3264; // height as fraction of mark height

  late final AnimationController _controller;
  late final Animation<double> _appear;
  late final Animation<double> _pop;
  late final Animation<double> _reveal;
  late final Animation<double> _fadeOut;
  late final Animation<double> _expand;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    CurvedAnimation seg(double a, double b, Curve c) => CurvedAnimation(
      parent: _controller,
      curve: Interval(a, b, curve: c),
    );

    _appear = seg(0.0, 0.15, Curves.easeOut); // logo fades in
    _pop = seg(0.0, 0.25, Curves.easeOutBack); // logo pops
    _reveal = seg(0.25, 0.48, Curves.easeOutCubic); // "pex" slides out
    _fadeOut = seg(0.62, 0.74, Curves.easeIn); // A + pex fade away
    _expand = seg(0.62, 1.0, Curves.easeInOutCubic); // dot floods the screen

    _controller.forward().whenComplete(_goNext);
  }

  void _goNext() {
    if (_navigated || !mounted) return;
    _navigated = true;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: AppRoutes.welcome),
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    const markW = _logoHeight * _markAspect;
    const dotW = markW * _dotW;
    const dotH = _logoHeight * _dotH;

    // Scale needed so the dot's smaller radius reaches the farthest corner.
    final endScale = (math.sqrt(screen.width * screen.width +
        screen.height * screen.height) /
        (dotH / 2)) *
        1.1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.midnightBlack,
        body: Stack(
          children: [
            Center(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final keep = 1 - _fadeOut.value;
                  // Exponential growth feels smooth from tiny to huge
                  final dotScale = math.pow(endScale, _expand.value).toDouble();

                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                        opacity: _appear.value,
                        child: Transform.scale(
                          scale: 0.5 + 0.5 * _pop.value,
                          child: SizedBox(
                            width: markW,
                            height: _logoHeight,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // The A (fades out at the end)
                                Opacity(
                                  opacity: keep,
                                  child: const AppLogo(
                                    part: AppLogoPart.markNoDot,
                                    height: _logoHeight,
                                  ),
                                ),
                                // The dot (grows to fill the screen)
                                Positioned(
                                  left: _dotCx * markW - dotW / 2,
                                  top: _dotCy * _logoHeight - dotH / 2,
                                  width: dotW,
                                  height: dotH,
                                  child: Transform.scale(
                                    scale: dotScale,
                                    child: const DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: AppColors.limeNeon,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // "pex" slides out beside the mark
                      Opacity(
                        opacity: keep,
                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: _reveal.value,
                            child: Opacity(
                              opacity: _reveal.value,
                              child: const AppLogo(
                                part: AppLogoPart.wordmark,
                                height: _logoHeight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) => Opacity(
                    opacity: _appear.value * (1 - _fadeOut.value),
                    child: child,
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor:
                      AppColors.pureWhite.withValues(alpha: 0.7),
                    ),
                    onPressed: _goNext,
                    child: const Text('Skip Intro'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}