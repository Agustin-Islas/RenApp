import 'package:flutter/material.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

enum WeeklyFluidStatus {
  ultrafiltration,
  retention,
  neutral,
  noData,
}

class WeeklyFluidSummaryItem {
  final int weekNumber;
  final String dateRangeLabel;
  /// Promedio diario con signo según la convención clínica (`infusión - drenaje`):
  /// - Negativo (`< 0`): Ultrafiltración (extracción neta de líquido)
  /// - Positivo (`> 0`): Retención hídrica
  /// - Cero (`0`): Neutro o sin datos
  final int averageValue;
  final WeeklyFluidStatus status;
  final int closedDays;
  final int rawSum;

  const WeeklyFluidSummaryItem({
    required this.weekNumber,
    required this.dateRangeLabel,
    required this.averageValue,
    required this.status,
    required this.closedDays,
    required this.rawSum,
  });

  /// Construye un ítem de resumen preservando el signo algebraico de `infusión - drenaje`.
  factory WeeklyFluidSummaryItem.fromRange({
    required int weekNumber,
    required String dateRangeLabel,
    required int closedDays,
    required int rawSum,
  }) {
    if (closedDays <= 0) {
      return WeeklyFluidSummaryItem(
        weekNumber: weekNumber,
        dateRangeLabel: dateRangeLabel,
        averageValue: 0,
        status: WeeklyFluidStatus.noData,
        closedDays: 0,
        rawSum: 0,
      );
    }

    final avg = (rawSum / closedDays).round();
    final WeeklyFluidStatus status;
    if (rawSum < 0) {
      status = WeeklyFluidStatus.ultrafiltration;
    } else if (rawSum > 0) {
      status = WeeklyFluidStatus.retention;
    } else {
      status = WeeklyFluidStatus.neutral;
    }

    return WeeklyFluidSummaryItem(
      weekNumber: weekNumber,
      dateRangeLabel: dateRangeLabel,
      averageValue: avg,
      status: status,
      closedDays: closedDays,
      rawSum: rawSum,
    );
  }

  /// Valor formateado conservando el signo clínico (`infusión - drenaje`):
  /// - UF: "-380 ml/día" (promedio negativo = extracción neta)
  /// - Retención: "+150 ml/día" (promedio positivo = retención)
  /// - Neutro: "0 ml/día"
  /// - Sin datos: "-- ml/día"
  String get formattedValue {
    switch (status) {
      case WeeklyFluidStatus.ultrafiltration:
        if (averageValue == 0) return '0 ml/día';
        final signed = averageValue > 0 ? -averageValue : averageValue;
        return '$signed ml/día';
      case WeeklyFluidStatus.retention:
        if (averageValue == 0) return '0 ml/día';
        final signed = averageValue < 0 ? -averageValue : averageValue;
        return '+$signed ml/día';
      case WeeklyFluidStatus.neutral:
        return '0 ml/día';
      case WeeklyFluidStatus.noData:
        return '-- ml/día';
    }
  }

  /// Etiqueta del chip de estado: "UF", "Retención", "Neutro", "Sin datos"
  String get statusLabel {
    switch (status) {
      case WeeklyFluidStatus.ultrafiltration:
        return 'UF';
      case WeeklyFluidStatus.retention:
        return 'Retención';
      case WeeklyFluidStatus.neutral:
        return 'Neutro';
      case WeeklyFluidStatus.noData:
        return 'Sin datos';
    }
  }

  /// Tooltip explicativo según la convención clínica validada:
  String get tooltipMessage {
    switch (status) {
      case WeeklyFluidStatus.ultrafiltration:
        return 'Ultrafiltración (UF): Promedio diario negativo (infusión - drenaje). Indica que extrajo más líquido del que infundió.';
      case WeeklyFluidStatus.retention:
        return 'Retención: Promedio diario positivo (infusión - drenaje). Indica que drenó menos líquido del que infundió.';
      case WeeklyFluidStatus.neutral:
        return 'Neutro: Promedio diario neutro. La infusión y el drenaje fueron iguales.';
      case WeeklyFluidStatus.noData:
        return 'Sin datos: Período sin jornadas clínicas finalizadas.';
    }
  }
}

/// Utilidades compartidas de jornada clínica para calculadoras de UF/retención.
abstract final class ClinicalSessionDateHelper {
  static DateTime currentClinicalDate([DateTime? now]) {
    final reference = now ?? DateTime.now();
    return reference.hour < 2
        ? DateUtils.dateOnly(reference.subtract(const Duration(days: 1)))
        : DateUtils.dateOnly(reference);
  }

  static DateTime? resolveClinicalDay(SessionDto session) {
    final date = parseDate(session.date);
    if (date == null) return null;

    var day = DateUtils.dateOnly(date);
    final hourStr = session.hour;
    if (hourStr != null && hourStr.isNotEmpty) {
      final timeParts = hourStr.split(':');
      if (timeParts.isNotEmpty) {
        final h = int.tryParse(timeParts[0]);
        if (h != null && h < 2) {
          day = day.subtract(const Duration(days: 1));
        }
      }
    }
    return day;
  }

  static int sessionPartial(SessionDto session) {
    return session.partial ?? ((session.infusion ?? 0) - (session.drainage ?? 0));
  }

  static DateTime? parseDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return null;
    final iso = DateTime.tryParse(dateStr);
    if (iso != null) return iso;
    final parts = dateStr.split(RegExp(r'[/.-]'));
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final y = int.tryParse(parts[2]);
      if (d != null && m != null && y != null) {
        if (y > 1000 && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return DateTime(y, m, d);
        }
        if (d > 1000 && m >= 1 && m <= 12 && y >= 1 && y <= 31) {
          return DateTime(d, m, y);
        }
      }
    }
    return null;
  }
}

class MonthlyUltrafiltrationSummary {
  final int totalChanges;
  final List<int> weeklyUltrafiltration;
  final List<int> weekDayCounts;
  final int elapsedDays;
  final List<WeeklyFluidSummaryItem> weeklyItems;

  const MonthlyUltrafiltrationSummary({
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

  /// Resumen consolidado del mes con el mismo criterio de signo que las semanas.
  WeeklyFluidSummaryItem get monthlyItem => WeeklyFluidSummaryItem.fromRange(
        weekNumber: 0,
        dateRangeLabel: 'Mensual',
        closedDays: totalClosedDays,
        rawSum: totalBalance,
      );

  factory MonthlyUltrafiltrationSummary.empty(DateTime month) {
    final monthStart = DateUtils.dateOnly(DateTime(month.year, month.month, 1));
    final monthEnd = DateUtils.dateOnly(
      DateTime(month.year, month.month + 1, 0),
    );
    final now = DateUtils.dateOnly(DateTime.now());

    int elapsed;
    if (now.isBefore(monthStart)) {
      elapsed = 0;
    } else if (now.isAfter(monthEnd)) {
      elapsed = monthEnd.day;
    } else {
      elapsed = now.day - 1;
    }

    final ranges = [
      'Días 1 - 7',
      'Días 8 - 14',
      'Días 15 - 21',
      'Días 22 - ${monthEnd.day}',
    ];

    final emptyItems = List.generate(
      4,
      (i) => WeeklyFluidSummaryItem.fromRange(
        weekNumber: i + 1,
        dateRangeLabel: ranges[i],
        closedDays: 0,
        rawSum: 0,
      ),
    );

    return MonthlyUltrafiltrationSummary(
      totalChanges: 0,
      weeklyUltrafiltration: const [0, 0, 0, 0],
      weekDayCounts: [7, 7, 7, monthEnd.day - 21],
      elapsedDays: elapsed,
      weeklyItems: emptyItems,
    );
  }
}

class MonthlyUltrafiltrationCalculator {
  static MonthlyUltrafiltrationSummary calculate({
    required DateTime month,
    required List<SessionDto> sessions,
    DateTime? nowOverride,
  }) {
    final monthStart = DateUtils.dateOnly(DateTime(month.year, month.month, 1));
    final monthEnd = DateUtils.dateOnly(
      DateTime(month.year, month.month + 1, 0),
    );

    final currentClinicalDate =
        ClinicalSessionDateHelper.currentClinicalDate(nowOverride);

    final actualWeekDayCounts = List<int>.filled(4, 0);
    for (int i = 1; i <= monthEnd.day; i++) {
      final currentDay = monthStart.add(Duration(days: i - 1));
      if (!currentDay.isBefore(currentClinicalDate)) break;

      final weekIndex = i <= 7
          ? 0
          : i <= 14
          ? 1
          : i <= 21
          ? 2
          : 3;
      actualWeekDayCounts[weekIndex]++;
    }

    final weekTotals = List<int>.filled(4, 0);
    var totalChanges = 0;

    for (final session in sessions) {
      final day = ClinicalSessionDateHelper.resolveClinicalDay(session);
      if (day == null) continue;
      if (day.isBefore(monthStart) || day.isAfter(monthEnd)) continue;
      if (!day.isBefore(currentClinicalDate)) continue;

      totalChanges++;
      final weekIndex = day.day <= 7
          ? 0
          : day.day <= 14
          ? 1
          : day.day <= 21
          ? 2
          : 3;
      if (weekIndex < 0 || weekIndex > 3) continue;
      weekTotals[weekIndex] += ClinicalSessionDateHelper.sessionPartial(session);
    }

    int elapsedDays;
    if (currentClinicalDate.isBefore(monthStart)) {
      elapsedDays = 0;
    } else if (currentClinicalDate.isAfter(monthEnd)) {
      elapsedDays = monthEnd.day;
    } else {
      elapsedDays = currentClinicalDate.day - 1;
    }

    final dateRanges = [
      'Días 1 - 7',
      'Días 8 - 14',
      'Días 15 - 21',
      'Días 22 - ${monthEnd.day}',
    ];

    final weeklyItems = List.generate(
      4,
      (i) => WeeklyFluidSummaryItem.fromRange(
        weekNumber: i + 1,
        dateRangeLabel: dateRanges[i],
        closedDays: actualWeekDayCounts[i],
        rawSum: weekTotals[i],
      ),
    );

    return MonthlyUltrafiltrationSummary(
      totalChanges: totalChanges,
      weeklyUltrafiltration: weeklyItems
          .map((e) => e.status == WeeklyFluidStatus.noData ? 0 : e.averageValue)
          .toList(),
      weekDayCounts: actualWeekDayCounts.map((c) => c == 0 ? 1 : c).toList(),
      elapsedDays: elapsedDays,
      weeklyItems: weeklyItems,
    );
  }
}
