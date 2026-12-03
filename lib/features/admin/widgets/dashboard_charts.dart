import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

/// 1250 -> "1.3k", 80 -> "80".
String _compact(double v) {
  if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
  if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
  return v.toStringAsFixed(v % 1 == 0 ? 0 : 1);
}

/// Shared white card with a title/subtitle used by every chart.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
    this.dark = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? AppColors.midnightBlack : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: dark ? AppColors.pureWhite : AppColors.midnightBlack,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart(this.message, {this.dark = false});

  final String message;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ),
    );
  }
}

// ───────────────────────── Revenue (line) ─────────────────────────

/// Animated gradient line chart: paid revenue per month.
class RevenueLineChart extends StatelessWidget {
  const RevenueLineChart({
    super.key,
    required this.labels,
    required this.values,
  });

  final List<String> labels;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final total = values.fold<double>(0, (a, b) => a + b);
    final hasData = values.length >= 2 && total > 0;

    return _ChartCard(
      dark: true,
      title: 'Revenue',
      subtitle: hasData
          ? 'Last 6 months • \$${_compact(total)} paid'
          : 'Last 6 months',
      child: !hasData
          ? const _EmptyChart('No paid payments in the last 6 months yet.')
          : SizedBox(
        height: 190,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(values.join(',')),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1000),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => CustomPaint(
            size: Size.infinite,
            painter: _LinePainter(
              labels: labels,
              values: values,
              progress: t,
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.labels,
    required this.values,
    required this.progress,
  });

  final List<String> labels;
  final List<double> values;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const bottomPad = 22.0;
    const topPad = 22.0;
    const sidePad = 14.0;
    final chartH = size.height - bottomPad - topPad;
    final chartW = size.width - sidePad * 2;
    final maxV = values.reduce(math.max) * 1.15;
    if (maxV <= 0) return;

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = topPad + chartH * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final stepX = chartW / (values.length - 1);
    final points = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          sidePad + i * stepX,
          topPad + chartH - (values[i] / maxV) * chartH * progress,
        ),
    ];

    // Smooth curve through the points.
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      line.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final area = Path.from(line)
      ..lineTo(points.last.dx, topPad + chartH)
      ..lineTo(points.first.dx, topPad + chartH)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.limeNeon.withValues(alpha: 0.35),
            AppColors.limeNeon.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.limeNeon
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 5, Paint()..color = AppColors.midnightBlack);
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..color = AppColors.limeNeon
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );

      // Value above each point (fades in with the animation).
      if (values[i] > 0) {
        final vp = TextPainter(
          text: TextSpan(
            text: _compact(values[i]),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85 * progress),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = (p.dx - vp.width / 2).clamp(0.0, size.width - vp.width);
        vp.paint(canvas, Offset(x, math.max(0.0, p.dy - 18)));
      }
    }

    for (var i = 0; i < labels.length && i < points.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (points[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.progress != progress || old.values != values;
}

// ───────────────────────── Bookings (bars) ─────────────────────────

/// Rounded bar chart: bookings per weekday, busiest day highlighted in lime.
class BookingsBarChart extends StatelessWidget {
  const BookingsBarChart({
    super.key,
    required this.labels,
    required this.values,
  });

  final List<String> labels;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final maxV = values.isEmpty ? 0.0 : values.reduce(math.max);
    final total = values.fold<double>(0, (a, b) => a + b);

    return _ChartCard(
      title: 'Bookings',
      subtitle: 'This week • ${total.toInt()} bookings',
      child: values.isEmpty
          ? const _EmptyChart('No booking data yet.')
          : SizedBox(
        height: 160,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(values.join(',')),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          values[i].toInt().toString(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: math.max(
                            4.0,
                            100.0 * (maxV == 0 ? 0.0 : values[i] / maxV) * t,
                          ),
                          decoration: BoxDecoration(
                            color: maxV > 0 && values[i] == maxV
                                ? AppColors.limeNeon
                                : AppColors.midnightBlack,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          i < labels.length ? labels[i] : '',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Plans (donut) ─────────────────────────

/// Donut chart: valid subscriptions per plan, with a legend.
class MembershipDonutChart extends StatelessWidget {
  const MembershipDonutChart({super.key, required this.distribution});

  /// plan name -> number of currently valid subscriptions.
  final Map<String, double> distribution;

  static const List<Color> _colors = [
    AppColors.limeNeon,
    AppColors.midnightBlack,
    Color(0xFF9AA0A6),
    Color(0xFFB08D57),
    Color(0xFF506600),
    Color(0xFF5B8DEF),
  ];

  @override
  Widget build(BuildContext context) {
    final total = distribution.values.fold<double>(0, (a, b) => a + b);
    final names = distribution.keys.toList();

    if (total <= 0) {
      return const _ChartCard(
        title: 'Members by plan',
        subtitle: 'Active members only',
        child: _EmptyChart('No active members with a plan yet.'),
      );
    }

    return _ChartCard(
      title: 'Members by plan',
      subtitle: 'Active members only • suspended & expired excluded',
      child: Row(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(distribution.toString()),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => CustomPaint(
                painter: _DonutPainter(
                  values: distribution.values.toList(),
                  colors: _colors,
                  progress: t,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        total.toInt().toString(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'active',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < names.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: _colors[i % _colors.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            names[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        Text(
                          '${distribution[names[i]]!.toInt()} '
                              '(${(distribution[names[i]]! / total * 100).round()}%)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.values,
    required this.colors,
    required this.progress,
  });

  final List<double> values;
  final List<Color> colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    const gap = 0.04;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;
    var start = -math.pi / 2;

    for (var i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * 2 * math.pi * progress;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.values != values;
}