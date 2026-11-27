import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// One calendar day's hit count.
class DayBucket {
  const DayBucket(this.day, this.count);

  final DateTime day;
  final int count;
}

/// Daily bar chart of blocked hits, per the DESIGN.md bar-chart recipe:
/// a row of equal-width bars on a `surface-alt` baseline, inactive bars in
/// `primary` at 20% alpha, the focal (most recent) day in full `primary`.
/// Bars are flat at the bottom with `rounded-t-sm` tops only.
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({super.key, required this.hits});

  final List<Hit> hits;

  /// Hits grouped by local calendar day, oldest day first.
  static List<DayBucket> bucketsFor(List<Hit> hits) {
    final byDay = <DateTime, int>{};
    for (final hit in hits) {
      final day = DateTime(hit.at.year, hit.at.month, hit.at.day);
      byDay[day] = (byDay[day] ?? 0) + 1;
    }
    return byDay.entries
        .map((entry) => DayBucket(entry.key, entry.value))
        .toList()
      ..sort((a, b) => a.day.compareTo(b.day));
  }

  @override
  Widget build(BuildContext context) {
    final buckets = bucketsFor(hits);
    if (buckets.isEmpty) {
      return const SizedBox.shrink();
    }

    final focal = buckets.last;
    final maxCount = buckets.fold<int>(
      0,
      (max, bucket) => bucket.count > max ? bucket.count : max,
    );
    // primary #F7A5A5 at 20% alpha (Color.withOpacity is deprecated in 3.47).
    final primary20 = Color.fromARGB(51, 247, 165, 165);

    return Container(
      color: PsColors.surfaceAlt, // surface-alt baseline (#27272A)
      child: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: BarChart(
            BarChartData(
              maxY: (maxCount < 1 ? 1 : maxCount).toDouble(),
              barTouchData: BarTouchData(enabled: false),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(show: false),
              titlesData: FlTitlesData(show: false),
              barGroups: buckets.asMap().entries.map((entry) {
                final index = entry.key;
                final bucket = entry.value;
                final isFocal = bucket == focal;
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: bucket.count.toDouble(),
                      color: isFocal ? PsColors.primary : primary20,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(4), // rounded-t-sm only; flat bottom
                      ),
                      width: 14,
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
