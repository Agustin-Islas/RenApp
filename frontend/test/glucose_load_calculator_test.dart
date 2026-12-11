import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/sessions/models/glucose_load_calculator.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

void main() {
  group('GlucoseLoadCalculator Tests', () {
    test('Pairs Infusion(i) - Drainage(i+1) independently of next infusion volume or concentration', () {
      final month = DateTime(2026, 12, 1);
      final sessions = [
        // Bag 1 (4.25%): infuses 2000 ml at 08:00
        SessionDto(
          id: '1',
          date: '2026-12-05',
          hour: '08:00',
          concentration: 4.25,
          infusion: 2000,
          drainage: 2100,
          partial: -100,
        ),
        // Bag 2 (1.5%): drains 2500 ml from Bag 1, infuses 1222 ml (partial=-1278)
        // Real yield of Bag 1 = 2000 - 2500 = -500 ml (NOT -1278!)
        SessionDto(
          id: '2',
          date: '2026-12-05',
          hour: '14:00',
          concentration: 1.5,
          infusion: 1222,
          drainage: 2500,
          partial: -1278,
        ),
      ];

      final summary = GlucoseLoadCalculator.calculate(
        month: month,
        sessions: sessions,
      );

      expect(summary.totalBags, 2);

      final item15 = summary.items.firstWhere((e) => e.concentration == 1.5);
      expect(item15.bagCount, 1);
      expect(item15.pairedCount, 0);
      expect(item15.avgYieldMl, isNull);

      final item425 = summary.items.firstWhere((e) => e.concentration == 4.25);
      expect(item425.bagCount, 1);
      expect(item425.pairedCount, 1);
      expect(item425.avgYieldMl, -500);
    });

    test('Ignores pairing when gap exceeds 24 hours', () {
      final month = DateTime(2026, 12, 1);
      final sessions = [
        SessionDto(
          id: '1',
          date: '2026-12-01',
          hour: '08:00',
          concentration: 2.3,
          infusion: 2000,
          drainage: 2000,
        ),
        // 25 hours later -> missing intermediate exchanges, must not pair
        SessionDto(
          id: '2',
          date: '2026-12-02',
          hour: '09:00',
          concentration: 1.5,
          infusion: 2000,
          drainage: 2600,
        ),
      ];

      final summary = GlucoseLoadCalculator.calculate(
        month: month,
        sessions: sessions,
      );

      final item23 = summary.items.firstWhere((e) => e.concentration == 2.3);
      expect(item23.bagCount, 1);
      expect(item23.pairedCount, 0);
      expect(item23.avgYieldMl, isNull);
    });

    test('Uses first day of next month as carryover drainage without counting it in current month totalBags', () {
      final month = DateTime(2026, 11, 1);
      final sessions = [
        SessionDto(
          id: 'nov-last',
          date: '2026-11-30',
          clinicalDate: '2026-11-30',
          hour: '22:00',
          concentration: 4.25,
          infusion: 2000,
          drainage: 2100,
        ),
      ];
      final carryover = [
        SessionDto(
          id: 'dec-first',
          date: '2026-12-01',
          clinicalDate: '2026-12-01',
          hour: '07:00',
          concentration: 1.5,
          infusion: 2000,
          drainage: 2450,
        ),
        // Duplicate ID should be deduplicated cleanly
        SessionDto(
          id: 'nov-last',
          date: '2026-11-30',
          clinicalDate: '2026-11-30',
          hour: '22:00',
          concentration: 4.25,
          infusion: 2000,
          drainage: 2100,
        ),
      ];

      final summary = GlucoseLoadCalculator.calculate(
        month: month,
        sessions: sessions,
        carryoverSessions: carryover,
      );

      expect(summary.totalBags, 1);
      expect(summary.items.length, 1);
      expect(summary.items.first.concentration, 4.25);
      expect(summary.items.first.bagCount, 1);
      expect(summary.items.first.pairedCount, 1);
      expect(summary.items.first.avgYieldMl, -450);
    });
  });
}
