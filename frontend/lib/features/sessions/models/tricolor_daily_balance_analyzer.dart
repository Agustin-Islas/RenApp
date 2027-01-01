import 'package:flutter/material.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

enum DailyBalanceZone {
  optimalUf,
  lowUfWarning,
  retention,
  noData,
}

class TricolorDayEntry {
  final int day;
  final double balanceMl;
  final DailyBalanceZone zone;

  const TricolorDayEntry({
    required this.day,
    required this.balanceMl,
    required this.zone,
  });
}

class TricolorMonthlyResult {
  final List<TricolorDayEntry> days;
  final double? optimalReferenceMl;
  final double? yellowThresholdMl;
  final bool usingCustomTarget;
  final int optimalCount;
  final int warningCount;
  final int retentionCount;

  const TricolorMonthlyResult({
    required this.days,
    required this.optimalReferenceMl,
    required this.yellowThresholdMl,
    required this.usingCustomTarget,
    required this.optimalCount,
    required this.warningCount,
    required this.retentionCount,
  });

  int get daysWithDataCount => optimalCount + warningCount + retentionCount;

  double get optimalPct =>
      daysWithDataCount > 0 ? (optimalCount / daysWithDataCount) * 100 : 0;

  double get warningPct =>
      daysWithDataCount > 0 ? (warningCount / daysWithDataCount) * 100 : 0;

  double get retentionPct =>
      daysWithDataCount > 0 ? (retentionCount / daysWithDataCount) * 100 : 0;
}

abstract final class TricolorDailyBalanceAnalyzer {
  static const double warningRatioOfOptimal = 0.5;
  static const double autoFallbackMinUfMagnitude = 200.0;
  static const int autoFallbackMinNegativeDays = 2;

  static TricolorMonthlyResult analyze({
    required DateTime month,
    required List<SessionDto> sessions,
    int? targetDailyUfMl,
    DateTime? nowOverride,
  }) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final now = nowOverride ?? DateTime.now();
    int daysToShow = daysInMonth;
    if (month.year == now.year && month.month == now.month) {
      daysToShow = now.day;
    }

    final dailyTotals = List<double>.filled(daysInMonth, 0);
    final hasSessionsOnDay = List<bool>.filled(daysInMonth, false);

    for (final s in sessions) {
      if (s.effectiveDate == null) continue;
      final dt = DateTime.tryParse(s.effectiveDate!);
      if (dt == null || dt.year != month.year || dt.month != month.month) {
        continue;
      }
      final idx = dt.day - 1;
      final total = (s.partial ?? ((s.infusion ?? 0) - (s.drainage ?? 0))).toDouble();
      dailyTotals[idx] += total;
      hasSessionsOnDay[idx] = true;
    }

    double? optimalRefMl;
    bool usingCustomTarget = false;
    if (targetDailyUfMl != null && targetDailyUfMl < 0) {
      optimalRefMl = targetDailyUfMl.toDouble();
      usingCustomTarget = true;
    } else {
      double negativeSum = 0;
      int negativeCount = 0;
      for (int i = 0; i < daysToShow; i++) {
        if (hasSessionsOnDay[i] && dailyTotals[i] < 0) {
          negativeSum += dailyTotals[i];
          negativeCount++;
        }
      }
      if (negativeCount >= autoFallbackMinNegativeDays) {
        final avgNeg = negativeSum / negativeCount;
        if (avgNeg <= -autoFallbackMinUfMagnitude) {
          optimalRefMl = avgNeg;
        }
      }
    }

    final double? yellowThresholdMl =
        optimalRefMl != null ? optimalRefMl * warningRatioOfOptimal : null;

    int optimalCount = 0;
    int warningCount = 0;
    int retentionCount = 0;
    final entries = <TricolorDayEntry>[];

    for (int i = 0; i < daysToShow; i++) {
      final val = dailyTotals[i];
      final DailyBalanceZone zone;
      if (!hasSessionsOnDay[i]) {
        zone = DailyBalanceZone.noData;
      } else if (val > 0) {
        zone = DailyBalanceZone.retention;
        retentionCount++;
      } else if (yellowThresholdMl != null && val > yellowThresholdMl) {
        zone = DailyBalanceZone.lowUfWarning;
        warningCount++;
      } else {
        zone = DailyBalanceZone.optimalUf;
        optimalCount++;
      }
      entries.add(TricolorDayEntry(day: i + 1, balanceMl: val, zone: zone));
    }

    return TricolorMonthlyResult(
      days: entries,
      optimalReferenceMl: optimalRefMl,
      yellowThresholdMl: yellowThresholdMl,
      usingCustomTarget: usingCustomTarget,
      optimalCount: optimalCount,
      warningCount: warningCount,
      retentionCount: retentionCount,
    );
  }
}
