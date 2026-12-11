import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/custom_range_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

void main() {
  group('MonthlyUltrafiltrationCalculator Tests', () {
    test('Calculates UF (negative avg) and Retention (positive avg) preserving clinical sign', () {
      final month = DateTime(2026, 11, 1);
      final now = DateTime(2026, 11, 29, 10, 0); // 28 closed days (Nov 1..28)

      // Week 1 (Nov 1..7, 7 closed days): sum = -3500 => avg = -500 (UF)
      // Week 2 (Nov 8..14, 7 closed days): sum = +1400 => avg = +200 (Retención)
      // Week 3 (Nov 15..21, 7 closed days): sum = -2100 => avg = -300 (UF)
      // Week 4 (Nov 22..28, 7 closed days): sum = -1400 => avg = -200 (UF)
      // Note: Nov 29 session should be excluded as not closed yet.
      final sessions = [
        SessionDto(date: '2026-11-01', hour: '08:00', infusion: 2000, drainage: 2500, partial: -500),
        SessionDto(date: '2026-11-02', hour: '08:00', infusion: 2000, drainage: 5000, partial: -3000),
        // Post-midnight exchange on Nov 15 00:30 belongs to clinical day Nov 14 (Week 2!)
        SessionDto(date: '2026-11-15', hour: '00:30', infusion: 2000, drainage: 600, partial: 1400),
        SessionDto(date: '2026-11-16', hour: '08:00', infusion: 2000, drainage: 4100, partial: -2100),
        SessionDto(date: '2026-11-22', hour: '08:00', infusion: 2000, drainage: 3400, partial: -1400),
        SessionDto(date: '2026-11-29', hour: '08:00', infusion: 2000, drainage: 2900, partial: -900),
      ];

      final summary = MonthlyUltrafiltrationCalculator.calculate(
        month: month,
        sessions: sessions,
        nowOverride: now,
      );

      expect(summary.weeklyItems.length, 4);
      expect(summary.totalChanges, 5);
      expect(summary.weeklyItems[0].dateRangeLabel, 'Días 1 - 7');
      expect(summary.weeklyItems[3].dateRangeLabel, 'Días 22 - 30');

      expect(summary.weeklyItems[0].status, WeeklyFluidStatus.ultrafiltration);
      expect(summary.weeklyItems[0].averageValue, -500);
      expect(summary.weeklyItems[0].formattedValue, '-500 ml/día');

      expect(summary.weeklyItems[1].status, WeeklyFluidStatus.retention);
      expect(summary.weeklyItems[1].averageValue, 200);
      expect(summary.weeklyItems[1].formattedValue, '+200 ml/día');

      expect(summary.weeklyItems[2].status, WeeklyFluidStatus.ultrafiltration);
      expect(summary.weeklyItems[2].averageValue, -300);
      expect(summary.weeklyItems[2].formattedValue, '-300 ml/día');

      expect(summary.weeklyItems[3].status, WeeklyFluidStatus.ultrafiltration);
      expect(summary.weeklyItems[3].averageValue, -200);
      expect(summary.weeklyItems[3].formattedValue, '-200 ml/día');

      expect(summary.weeklyUltrafiltration, [-500, 200, -300, -200]);

      // Monthly consolidated: (-3500 + 1400 - 2100 - 1400) / 28 = -5600 / 28 = -200
      expect(summary.monthlyItem.status, WeeklyFluidStatus.ultrafiltration);
      expect(summary.monthlyItem.averageValue, -200);
      expect(summary.monthlyItem.formattedValue, '-200 ml/día');
    });

    test('February date range ends on 28 (or 29)', () {
      final febMonth = DateTime(2025, 2, 1);
      final summary = MonthlyUltrafiltrationCalculator.calculate(
        month: febMonth,
        sessions: [],
        nowOverride: DateTime(2025, 3, 5, 10, 0),
      );

      expect(summary.weeklyItems[3].dateRangeLabel, 'Días 22 - 28');
    });

    test('November date range ends on 30', () {
      final novMonth = DateTime(2026, 11, 1);
      final summary = MonthlyUltrafiltrationCalculator.calculate(
        month: novMonth,
        sessions: [],
        nowOverride: DateTime(2026, 12, 1, 10, 0),
      );

      expect(summary.weeklyItems[3].dateRangeLabel, 'Días 22 - 30');
    });

    test('WeeklyFluidSummaryItem formatting matches Hospital Penna clinical sign convention', () {
      const ufItem = WeeklyFluidSummaryItem(
        weekNumber: 1,
        dateRangeLabel: 'Días 1 - 7',
        averageValue: -380,
        status: WeeklyFluidStatus.ultrafiltration,
        closedDays: 7,
        rawSum: -2660,
      );

      expect(ufItem.statusLabel, 'UF');
      expect(ufItem.formattedValue, '-380 ml/día');
      expect(ufItem.tooltipMessage, contains('Promedio diario negativo'));

      const retItem = WeeklyFluidSummaryItem(
        weekNumber: 2,
        dateRangeLabel: 'Días 8 - 14',
        averageValue: 150,
        status: WeeklyFluidStatus.retention,
        closedDays: 7,
        rawSum: 1050,
      );

      expect(retItem.statusLabel, 'Retención');
      expect(retItem.formattedValue, '+150 ml/día');
      expect(retItem.tooltipMessage, contains('Promedio diario positivo'));

      const neutralItem = WeeklyFluidSummaryItem(
        weekNumber: 3,
        dateRangeLabel: 'Días 15 - 21',
        averageValue: 0,
        status: WeeklyFluidStatus.neutral,
        closedDays: 7,
        rawSum: 0,
      );

      expect(neutralItem.statusLabel, 'Neutro');
      expect(neutralItem.formattedValue, '0 ml/día');

      const noDataItem = WeeklyFluidSummaryItem(
        weekNumber: 4,
        dateRangeLabel: 'Días 22 - 30',
        averageValue: 0,
        status: WeeklyFluidStatus.noData,
        closedDays: 0,
        rawSum: 0,
      );

      expect(noDataItem.statusLabel, 'Sin datos');
      expect(noDataItem.formattedValue, '-- ml/día');
      expect(noDataItem.tooltipMessage, contains('Período sin jornadas clínicas finalizadas'));
    });
  });

  group('CustomRangeUltrafiltrationCalculator (28 days) Tests', () {
    test('Formats 4-week ranges from endDate backwards and preserves signed averages', () {
      final startDate = DateTime(2026, 9, 24);
      final endDate = DateTime(2026, 10, 21);
      final sessions = [
        SessionDto(date: '2026-09-25', hour: '08:00', infusion: 2000, drainage: 3400, partial: -1400),
        SessionDto(date: '2026-10-03', hour: '08:00', infusion: 2000, drainage: 1300, partial: 700),
      ];
      final summary = CustomRangeUltrafiltrationCalculator.calculate(
        startDate: startDate,
        endDate: endDate,
        sessions: sessions,
        nowOverride: DateTime(2026, 10, 22, 10, 0),
      );

      expect(summary.weeklyItems.length, 4);
      expect(summary.weeklyItems[0].dateRangeLabel, '24/09 - 30/09');
      expect(summary.weeklyItems[0].formattedValue, '-200 ml/día');
      expect(summary.weeklyItems[1].dateRangeLabel, '01/10 - 07/10');
      expect(summary.weeklyItems[1].formattedValue, '+100 ml/día');
      expect(summary.weeklyItems[2].dateRangeLabel, '08/10 - 14/10');
      expect(summary.weeklyItems[2].formattedValue, '0 ml/día');
      expect(summary.weeklyItems[3].dateRangeLabel, '15/10 - 21/10');
      expect(summary.weeklyItems[3].formattedValue, '0 ml/día');
      expect(summary.weeklyUltrafiltration, [-200, 100, 0, 0]);
    });
  });
}
