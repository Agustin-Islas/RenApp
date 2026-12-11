import 'package:flutter/material.dart';
import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

export 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart'
    show WeeklyFluidStatus, WeeklyFluidSummaryItem;

class CustomRangeUltrafiltrationSummary {
  final DateTime startDate;
  final DateTime endDate;
  final int totalChanges;
  final List<int> weeklyUltrafiltration;
  final List<int> weekDayCounts;
  final int elapsedDays;
  final List<WeeklyFluidSummaryItem> weeklyItems;

  const CustomRangeUltrafiltrationSummary({
    required this.startDate,
    required this.endDate,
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

  WeeklyFluidSummaryItem get periodSummaryItem =>
      WeeklyFluidSummaryItem.fromRange(
        weekNumber: 0,
        dateRangeLabel: 'Período',
        closedDays: totalClosedDays,
        rawSum: totalBalance,
      );
}

class CustomRangeUltrafiltrationCalculator {
  /// Calcula el resumen de UF/Retención para cualquier rango `[startDate, endDate]`.
  ///
  /// Divide el rango de atrás hacia adelante (desde `endDate` hasta `startDate`)
  /// en bloques de 7 días para que las semanas más recientes sean completas y,
  /// en caso de existir un resto `< 7` días, quede como último bloque.
  static CustomRangeUltrafiltrationSummary calculate({
    required DateTime startDate,
    required DateTime endDate,
    required List<SessionDto> sessions,
    DateTime? nowOverride,
  }) {
    final start = DateUtils.dateOnly(startDate);
    final rawEnd = DateUtils.dateOnly(endDate);
    final end = rawEnd.isBefore(start) ? start : rawEnd;

    final currentClinicalDate =
        ClinicalSessionDateHelper.currentClinicalDate(nowOverride);

    final List<({DateTime start, DateTime end})> reversedBlocks = [];
    DateTime cursorEnd = end;
    while (!cursorEnd.isBefore(start)) {
      final candidateStart = cursorEnd.subtract(const Duration(days: 6));
      final blockStart =
          candidateStart.isBefore(start) ? start : candidateStart;
      reversedBlocks.add((start: blockStart, end: cursorEnd));
      cursorEnd = blockStart.subtract(const Duration(days: 1));
    }
    final blocks = reversedBlocks.reversed.toList();

    final weekCount = blocks.length;
    final weekClosedDays = List<int>.filled(weekCount, 0);
    final weekTotals = List<int>.filled(weekCount, 0);

    for (int i = 0; i < weekCount; i++) {
      final block = blocks[i];
      DateTime d = block.start;
      while (!d.isAfter(block.end)) {
        if (d.isBefore(currentClinicalDate)) {
          weekClosedDays[i]++;
        }
        d = d.add(const Duration(days: 1));
      }
    }

    var totalChanges = 0;
    for (final session in sessions) {
      final day = ClinicalSessionDateHelper.resolveClinicalDay(session);
      if (day == null) continue;
      if (day.isBefore(start) || day.isAfter(end)) continue;
      if (!day.isBefore(currentClinicalDate)) continue;

      totalChanges++;

      for (int i = 0; i < weekCount; i++) {
        final block = blocks[i];
        if (!day.isBefore(block.start) && !day.isAfter(block.end)) {
          weekTotals[i] += ClinicalSessionDateHelper.sessionPartial(session);
          break;
        }
      }
    }

    String formatDayMonth(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

    final weeklyItems = List.generate(weekCount, (i) {
      final block = blocks[i];
      final weekRangeLabel =
          '${formatDayMonth(block.start)} - ${formatDayMonth(block.end)}';
      return WeeklyFluidSummaryItem.fromRange(
        weekNumber: i + 1,
        dateRangeLabel: weekRangeLabel,
        closedDays: weekClosedDays[i],
        rawSum: weekTotals[i],
      );
    });

    final totalClosedDays =
        weekClosedDays.fold<int>(0, (sum, days) => sum + days);

    return CustomRangeUltrafiltrationSummary(
      startDate: start,
      endDate: end,
      totalChanges: totalChanges,
      weeklyUltrafiltration: weeklyItems
          .map((e) => e.status == WeeklyFluidStatus.noData ? 0 : e.averageValue)
          .toList(),
      weekDayCounts: weekClosedDays,
      elapsedDays: totalClosedDays,
      weeklyItems: weeklyItems,
    );
  }
}
