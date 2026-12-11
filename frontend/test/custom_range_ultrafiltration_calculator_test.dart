import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/sessions/models/custom_range_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

void main() {
  group('CustomRangeUltrafiltrationCalculator Tests', () {
    test('32-day range creates 5 weeks from endDate backwards with 4-day incomplete last week', () {
      // Nov 1 .. Dec 2 = 32 days => 4 full weeks (7d) + 1 incomplete week (4d: Nov 1..4)
      final startDate = DateTime(2026, 11, 1);
      final endDate = DateTime(2026, 12, 2);
      final sessions = [
        // Incomplete week 5 (Nov 1..4, 4 days): total = -1200 => -300 ml/día
        SessionDto(date: '2026-11-02', hour: '10:00', infusion: 2000, drainage: 3200, partial: -1200),
        // Week 1 (Nov 26..Dec 2, 7 days): total = +700 => +100 ml/día
        SessionDto(date: '2026-11-28', hour: '10:00', infusion: 2000, drainage: 1300, partial: 700),
      ];

      final summary = CustomRangeUltrafiltrationCalculator.calculate(
        startDate: startDate,
        endDate: endDate,
        sessions: sessions,
        nowOverride: DateTime(2026, 12, 3, 10, 0),
      );

      expect(summary.weeklyItems.length, 5);
      // Semana 1 = más antigua (incompleta: 01/11 - 04/11, 4 días)
      expect(summary.weeklyItems[0].dateRangeLabel, '01/11 - 04/11');
      expect(summary.weeklyItems[0].closedDays, 4);
      expect(summary.weeklyItems[0].formattedValue, '-300 ml/día');

      // Semana 5 = más reciente (completa: 26/11 - 02/12, 7 días)
      expect(summary.weeklyItems[4].dateRangeLabel, '26/11 - 02/12');
      expect(summary.weeklyItems[4].closedDays, 7);
      expect(summary.weeklyItems[4].formattedValue, '+100 ml/día');

      // Period summary across all 32 closed days: (-1200 + 700) / 32 = -16 ml/día
      expect(summary.periodSummaryItem.closedDays, 32);
      expect(summary.periodSummaryItem.averageValue, -16);
      expect(summary.periodSummaryItem.formattedValue, '-16 ml/día');
    });

    test('Excludes unclosed current clinical day using 02:00 AM cutoff', () {
      final today = DateTime(2026, 12, 6);
      final sessions = [
        SessionDto(date: '2026-12-06', hour: '01:30', infusion: 2000, drainage: 2500, partial: -500),
      ];

      // At 2026-12-06 01:45 AM, clinical day is still Dec 5 => Dec 5 is unclosed!
      final summary = CustomRangeUltrafiltrationCalculator.calculate(
        startDate: DateTime(2026, 12, 5),
        endDate: today,
        sessions: sessions,
        nowOverride: DateTime(2026, 12, 6, 1, 45),
      );

      expect(summary.weeklyItems.length, 1);
      expect(summary.weeklyItems[0].closedDays, 0);
      expect(summary.weeklyItems[0].status, WeeklyFluidStatus.noData);
      expect(summary.weeklyItems[0].formattedValue, '-- ml/día');
    });
  });
}
