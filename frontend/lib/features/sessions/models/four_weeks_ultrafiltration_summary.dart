import 'package:flutter/material.dart';
import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

export 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart'
    show WeeklyFluidStatus, WeeklyFluidSummaryItem;

class FourWeeksUltrafiltrationSummary {
  final int totalChanges;
  final List<int> weeklyUltrafiltration;
  final List<int> weekDayCounts;
  final int elapsedDays;
  final List<WeeklyFluidSummaryItem> weeklyItems;

  const FourWeeksUltrafiltrationSummary({
    required this.totalChanges,
    required this.weeklyUltrafiltration,
    required this.weekDayCounts,
    required this.elapsedDays,
    required this.weeklyItems,
  });

  int get totalClosedDays =>
      weeklyItems.fold<int>(0, (sum, item) => sum + item.closedDays);

  int get totalBalance =>
      weeklyItems.fold<int>(0, (sum, item) => sum + item.rawSum);

  WeeklyFluidSummaryItem get periodSummaryItem => WeeklyFluidSummaryItem.fromRange(
        weekNumber: 0,
        dateRangeLabel: '4 Semanas',
        closedDays: totalClosedDays,
        rawSum: totalBalance,
      );

  factory FourWeeksUltrafiltrationSummary.empty() {
    final emptyItems = List.generate(
      4,
      (i) => WeeklyFluidSummaryItem.fromRange(
        weekNumber: i + 1,
        dateRangeLabel: 'Días ${i * 7 + 1} - ${(i + 1) * 7}',
        closedDays: 0,
        rawSum: 0,
      ),
    );

    return FourWeeksUltrafiltrationSummary(
      totalChanges: 0,
      weeklyUltrafiltration: const [0, 0, 0, 0],
      weekDayCounts: const [7, 7, 7, 7],
      elapsedDays: 28,
      weeklyItems: emptyItems,
    );
  }
}

class FourWeeksUltrafiltrationCalculator {
  static FourWeeksUltrafiltrationSummary calculate({
    required DateTime endDate,
    required List<SessionDto> sessions,
    DateTime? nowOverride,
  }) {
    // endDate es hoy; startDate es hoy - 27 días (ventana total de 28 días).
    final end = DateUtils.dateOnly(endDate);
    final start = end.subtract(const Duration(days: 27));
    final weekDayCounts = <int>[7, 7, 7, 7];

    final currentClinicalDate =
        ClinicalSessionDateHelper.currentClinicalDate(nowOverride);

    // Ajustar conteo de días cerrados transcurridos
    for (int i = 0; i <= 27; i++) {
      final currentDay = start.add(Duration(days: i));
      if (!currentDay.isBefore(currentClinicalDate)) {
        final weekIndex = i ~/ 7;
        if (weekIndex >= 0 && weekIndex < 4) {
          weekDayCounts[weekIndex]--;
        }
      }
    }

    final weekTotals = List<int>.filled(4, 0);
    var totalChanges = 0;

    for (final session in sessions) {
      final day = ClinicalSessionDateHelper.resolveClinicalDay(session);
      if (day == null) continue;
      if (day.isBefore(start) || day.isAfter(end)) continue;
      if (!day.isBefore(currentClinicalDate)) continue;

      totalChanges++;

      final differenceInDays = day.difference(start).inDays;
      final weekIndex = differenceInDays ~/ 7;
      if (weekIndex < 0 || weekIndex > 3) continue;

      weekTotals[weekIndex] += ClinicalSessionDateHelper.sessionPartial(session);
    }

    String formatDayMonth(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

    final weeklyItems = List.generate(4, (i) {
      final wStart = start.add(Duration(days: i * 7));
      final wEnd = start.add(Duration(days: i * 7 + 6));
      final weekRangeLabel = '${formatDayMonth(wStart)} - ${formatDayMonth(wEnd)}';

      return WeeklyFluidSummaryItem.fromRange(
        weekNumber: i + 1,
        dateRangeLabel: weekRangeLabel,
        closedDays: weekDayCounts[i],
        rawSum: weekTotals[i],
      );
    });

    return FourWeeksUltrafiltrationSummary(
      totalChanges: totalChanges,
      weeklyUltrafiltration: weeklyItems
          .map((e) => e.status == WeeklyFluidStatus.noData ? 0 : e.averageValue)
          .toList(),
      weekDayCounts: weekDayCounts.map((c) => c <= 0 ? 1 : c).toList(),
      elapsedDays: weekDayCounts.fold(0, (s, c) => s + (c > 0 ? c : 0)),
      weeklyItems: weeklyItems,
    );
  }
}
