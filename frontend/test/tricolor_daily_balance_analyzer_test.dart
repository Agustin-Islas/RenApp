import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';
import 'package:frontend_dialysis_record/features/sessions/models/tricolor_daily_balance_analyzer.dart';

SessionDto _daySession(String date, int partial) => SessionDto(
  id: '$date-$partial',
  date: date,
  clinicalDate: date,
  partial: partial,
);

void main() {
  test('Tricolor classifies optimal green, low-UF yellow, and retention red using custom target', () {
    final res = TricolorDailyBalanceAnalyzer.analyze(
      month: DateTime(2026, 11),
      targetDailyUfMl: -500,
      nowOverride: DateTime(2026, 12, 1),
      sessions: [
        _daySession('2026-11-01', -600), // <= -250 => Green
        _daySession('2026-11-02', -250), // == -250 => Green
        _daySession('2026-11-03', -120), // (-250, 0] => Yellow
        _daySession('2026-11-04', 0),    // (-250, 0] with sessions => Yellow
        _daySession('2026-11-05', 180),  // > 0 => Red
      ],
    );

    expect(res.usingCustomTarget, isTrue);
    expect(res.yellowThresholdMl, -250);
    expect(res.optimalCount, 2);
    expect(res.warningCount, 2);
    expect(res.retentionCount, 1);
    expect(res.daysWithDataCount, 5);
    expect(res.days[2].zone, DailyBalanceZone.lowUfWarning);
    expect(res.days[3].zone, DailyBalanceZone.lowUfWarning);
    expect(res.days[4].zone, DailyBalanceZone.retention);
  });

  test('Tricolor computes automatic negative-day mean fallback when no custom target exists', () {
    final res = TricolorDailyBalanceAnalyzer.analyze(
      month: DateTime(2026, 11),
      nowOverride: DateTime(2026, 12, 1),
      sessions: [
        _daySession('2026-11-01', -700),
        _daySession('2026-11-02', -500),
        _daySession('2026-11-03', -100),
      ],
    );

    // avgNeg = (-700 -500 -100) / 3 = -433.33 -> yellow threshold = -216.67
    expect(res.usingCustomTarget, isFalse);
    expect(res.optimalCount, 2);
    expect(res.warningCount, 1);
    expect(res.days[2].zone, DailyBalanceZone.lowUfWarning);
  });
}
