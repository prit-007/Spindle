import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Granularity for the activity trend chart in [ListeningChartsView].
enum ChartPeriod { daily, weekly, monthly }

/// Dedicated visualization page for Daily, Weekly, and Monthly listening
/// trends and Time-of-Day rhythm, keeping [ListeningRewindView] uncluttered.
class ListeningChartsView extends StatefulWidget {
  const ListeningChartsView({required this.stats, this.accentColor, super.key});

  final ListeningStats stats;
  final Color? accentColor;

  @override
  State<ListeningChartsView> createState() => _ListeningChartsViewState();
}

class _ListeningChartsViewState extends State<ListeningChartsView> {
  ChartPeriod _period = ChartPeriod.daily;

  List<({String label, int value})> _buildSeries() {
    final entries = widget.stats.playsPerDay.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) return const [];

    switch (_period) {
      case ChartPeriod.daily:
        final recent = entries.length > 10
            ? entries.sublist(entries.length - 10)
            : entries;
        return [
          for (final e in recent)
            (label: _shortMonthDay(e.key), value: e.value),
        ];
      case ChartPeriod.weekly:
        final buckets = <String, int>{};
        for (final e in entries) {
          final dt = DateTime.tryParse(e.key);
          if (dt == null) continue;
          final weekStart = dt.subtract(Duration(days: dt.weekday - 1));
          final key =
              '${weekStart.year.toString().padLeft(4, '0')}-'
              '${weekStart.month.toString().padLeft(2, '0')}-'
              '${weekStart.day.toString().padLeft(2, '0')}';
          buckets[key] = (buckets[key] ?? 0) + e.value;
        }
        final sorted = buckets.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        final recent = sorted.length > 8
            ? sorted.sublist(sorted.length - 8)
            : sorted;
        return [
          for (final e in recent)
            (label: _shortMonthDay(e.key), value: e.value),
        ];
      case ChartPeriod.monthly:
        const months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        final buckets = <String, int>{};
        for (final e in entries) {
          if (e.key.length < 7) continue;
          final monthKey = e.key.substring(0, 7);
          buckets[monthKey] = (buckets[monthKey] ?? 0) + e.value;
        }
        final sorted = buckets.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        final recent = sorted.length > 12
            ? sorted.sublist(sorted.length - 12)
            : sorted;
        return [
          for (final e in recent)
            (
              label: () {
                final parts = e.key.split('-');
                final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 1;
                return months[(m - 1).clamp(0, 11)];
              }(),
              value: e.value,
            ),
        ];
    }
  }

  static String _shortMonthDay(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final m = int.tryParse(parts[1]) ?? 0;
    final d = int.tryParse(parts[2]) ?? 0;
    return '$m/$d';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final accent = widget.accentColor ?? colors.primary;
    final series = _buildSeries();
    final totalPeriodPlays = series.fold<int>(0, (sum, p) => sum + p.value);

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Listening Charts'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).pop()),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FButton(
                    key: const Key('chart_period_daily'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    variant: _period == ChartPeriod.daily
                        ? FButtonVariant.primary
                        : FButtonVariant.secondary,
                    onPress: () => setState(() => _period = ChartPeriod.daily),
                    child: const Text('Daily'),
                  ),
                  FButton(
                    key: const Key('chart_period_weekly'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    variant: _period == ChartPeriod.weekly
                        ? FButtonVariant.primary
                        : FButtonVariant.secondary,
                    onPress: () => setState(() => _period = ChartPeriod.weekly),
                    child: const Text('Weekly'),
                  ),
                  FButton(
                    key: const Key('chart_period_monthly'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    variant: _period == ChartPeriod.monthly
                        ? FButtonVariant.primary
                        : FButtonVariant.secondary,
                    onPress: () =>
                        setState(() => _period = ChartPeriod.monthly),
                    child: const Text('Monthly'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13151A),
                  border: Border.all(color: const Color(0xFF242832)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              switch (_period) {
                                ChartPeriod.daily => 'Daily Plays',
                                ChartPeriod.weekly => 'Weekly Plays',
                                ChartPeriod.monthly => 'Monthly Plays',
                              },
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colors.foreground,
                              ),
                            ),
                          ),
                          Text(
                            '$totalPeriodPlays plays',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (series.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              'No activity recorded for this window yet.',
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 210,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _ListeningTrendChartPainter(
                              points: series,
                              accent: accent,
                              labelColor: colors.mutedForeground,
                              valueColor: colors.foreground,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13151A),
                  border: Border.all(color: const Color(0xFF242832)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Time-of-Day Distribution',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _TimeOfDayBars(
                        durations: widget.stats.timeOfDayDurations,
                        accent: accent,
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

class _ListeningTrendChartPainter extends CustomPainter {
  const _ListeningTrendChartPainter({
    required this.points,
    required this.accent,
    required this.labelColor,
    required this.valueColor,
  });

  final List<({String label, int value})> points;
  final Color accent;
  final Color labelColor;
  final Color valueColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const topPad = 22.0;
    const bottomPad = 26.0;
    final chartHeight = math.max(1.0, size.height - topPad - bottomPad);
    final maxVal = math.max(
      1,
      points.fold<int>(0, (m, p) => math.max(m, p.value)),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF242832)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + chartHeight * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotWidth = size.width / points.length;
    final barWidth = math.min(28.0, slotWidth * 0.48);
    final barCenters = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final item = points[i];
      final ratio = (item.value / maxVal).clamp(0.0, 1.0);
      final barHeight = math.max(4.0, ratio * chartHeight);
      final cx = slotWidth * i + slotWidth / 2;
      final topY = topPad + chartHeight - barHeight;
      barCenters.add(Offset(cx, topY));

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barWidth / 2, topY, barWidth, barHeight),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.92),
            accent.withValues(alpha: 0.25),
          ],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, barPaint);

      final valPainter = TextPainter(
        text: TextSpan(
          text: '${item.value}',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valPainter.paint(
        canvas,
        Offset(cx - valPainter.width / 2, math.max(0, topY - 15)),
      );

      final lblPainter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: TextStyle(fontSize: 10, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      lblPainter.paint(
        canvas,
        Offset(cx - lblPainter.width / 2, topPad + chartHeight + 8),
      );
    }

    if (barCenters.length > 1) {
      final path = Path()..moveTo(barCenters.first.dx, barCenters.first.dy);
      for (var i = 0; i < barCenters.length - 1; i++) {
        final p0 = barCenters[i];
        final p1 = barCenters[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      final linePaint = Paint()
        ..color = valueColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawPath(path, linePaint);

      final dotPaint = Paint()..color = valueColor;
      for (final c in barCenters) {
        canvas.drawCircle(c, 2.8, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ListeningTrendChartPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.accent != accent;
}

class _TimeOfDayBars extends StatelessWidget {
  const _TimeOfDayBars({required this.durations, required this.accent});

  final Map<String, Duration> durations;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    const order = ['Morning', 'Afternoon', 'Evening', 'Late Night'];
    var maxMs = 1;
    for (final d in durations.values) {
      if (d.inMilliseconds > maxMs) maxMs = d.inMilliseconds;
    }

    return Column(
      children: [
        for (final slot in order)
          Builder(
            builder: (context) {
              final d = durations[slot] ?? Duration.zero;
              final ratio = (d.inMilliseconds / maxMs).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 82,
                      child: Text(
                        slot,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          height: 8,
                          child: Stack(
                            children: [
                              const Positioned.fill(
                                child: ColoredBox(color: Color(0xFF1B1E26)),
                              ),
                              FractionallySizedBox(
                                widthFactor: ratio,
                                child: ColoredBox(color: accent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${d.inMinutes}m',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
