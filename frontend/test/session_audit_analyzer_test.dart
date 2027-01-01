import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_audit_analyzer.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

SessionDto _s({
  String? id = 'id-1',
  String? date = '2026-12-10',
  String? clinicalDate,
  String? hour = '12:00:00',
  String? createdAt,
}) {
  return SessionDto(
    id: id,
    date: date,
    clinicalDate: clinicalDate ?? date,
    hour: hour,
    createdAt: createdAt,
  );
}

void main() {
  final dec2026 = DateTime(2026, 12);

  group('SessionAuditAnalyzer latency thresholds', () {
    test('Handles boundaries -15m, 6h00m, 6h01m, 24h00m, 24h01m in UTC-3', () {
      // Declarado 12:00 UTC-3 = 15:00 UTC
      final res = SessionAuditAnalyzer.analyze(
        month: dec2026,
        monthSessions: [
          _s(id: 's1', createdAt: '2026-12-10T14:45:00Z'), // -15m => onTime
          _s(id: 's2', createdAt: '2026-12-10T14:44:00Z'), // -16m => futureDeclared
          _s(id: 's3', createdAt: '2026-12-10T21:00:00Z'), // +6h00m => onTime
          _s(id: 's4', createdAt: '2026-12-10T21:01:00Z'), // +6h01m => mildDelay
          _s(id: 's5', createdAt: '2026-12-11T15:00:00Z'), // +24h00m => mildDelay
          _s(id: 's6', createdAt: '2026-12-11T15:01:00Z'), // +24h01m => asyncDelayed
        ],
      );

      expect(res.bySessionId['s1']!.status, AuditTimelinessStatus.onTime);
      expect(res.bySessionId['s2']!.status, AuditTimelinessStatus.futureDeclared);
      expect(res.bySessionId['s3']!.status, AuditTimelinessStatus.onTime);
      expect(res.bySessionId['s4']!.status, AuditTimelinessStatus.mildDelay);
      expect(res.bySessionId['s5']!.status, AuditTimelinessStatus.mildDelay);
      expect(res.bySessionId['s6']!.status, AuditTimelinessStatus.asyncDelayed);
      expect(res.trackedSessions, 6);
      expect(res.onTimeCount, 2);
      expect(res.mildDelayCount, 2);
      expect(res.asyncDelayedCount, 1);
      expect(res.futureDeclaredCount, 1);
    });

    test('Night shift 01:00 AM uses calendar date (not clinicalDate)', () {
      // Turno trasnoche 06/12 01:00 (clinicalDate = 05/12), creado 06/12 01:05 (04:05 UTC)
      final res = SessionAuditAnalyzer.analyze(
        month: dec2026,
        monthSessions: [
          _s(
            id: 'night',
            date: '2026-12-06',
            clinicalDate: '2026-12-05',
            hour: '01:00:00',
            createdAt: '2026-12-06T04:05:00Z',
          ),
        ],
      );

      expect(res.bySessionId['night']!.status, AuditTimelinessStatus.onTime);
      expect(res.bySessionId['night']!.latency!.inMinutes, 5);
    });

    test('Legacy and malformed sessions are handled safely without exceptions', () {
      final res = SessionAuditAnalyzer.analyze(
        month: dec2026,
        monthSessions: [
          _s(id: 'leg', createdAt: null),
          _s(id: 'bad', hour: 'invalid', createdAt: '2026-12-10T15:00:00Z'),
        ],
      );

      expect(res.bySessionId['leg']!.status, AuditTimelinessStatus.legacy);
      expect(res.bySessionId['bad']!.status, AuditTimelinessStatus.untracked);
      expect(res.trackedSessions, 0);
    });
  });

  group('SessionAuditAnalyzer burst detection', () {
    test('Detects >= 3 distinct clinical days in <= 10 min and ignores same-day bags', () {
      final res = SessionAuditAnalyzer.analyze(
        month: dec2026,
        monthSessions: [
          _s(id: 'a', clinicalDate: '2026-12-01', createdAt: '2026-12-05T21:00:00Z'),
          _s(id: 'b', clinicalDate: '2026-12-02', createdAt: '2026-12-05T21:04:00Z'),
          _s(id: 'c', clinicalDate: '2026-12-03', createdAt: '2026-12-05T21:09:00Z'),
          // Same-day 3 bags in 2 min -> not a burst
          _s(id: 'd1', clinicalDate: '2026-12-10', createdAt: '2026-12-10T15:00:00Z'),
          _s(id: 'd2', clinicalDate: '2026-12-10', createdAt: '2026-12-10T15:01:00Z'),
          _s(id: 'd3', clinicalDate: '2026-12-10', createdAt: '2026-12-10T15:02:00Z'),
        ],
      );

      expect(res.burstEvents.length, 1);
      expect(res.burstEvents.first.affectedClinicalDays, ['2026-12-01', '2026-12-02', '2026-12-03']);
      expect(res.bySessionId['a']!.inBurst, isTrue);
      expect(res.bySessionId['d1']!.inBurst, isFalse);
    });

    test('Merges overlapping burst windows reporting actual duration (12 min) and crosses month boundary', () {
      final res = SessionAuditAnalyzer.analyze(
        month: dec2026,
        monthSessions: [
          _s(id: 'm1', date: '2026-12-01', createdAt: '2026-12-02T21:04:00Z'),
          _s(id: 'm2', date: '2026-12-02', createdAt: '2026-12-02T21:08:00Z'),
          _s(id: 'm3', date: '2026-12-03', createdAt: '2026-12-02T21:12:00Z'),
        ],
        boundarySessions: [
          _s(id: 'prev', date: '2026-11-30', createdAt: '2026-12-02T21:00:00Z'),
        ],
      );

      expect(res.burstEvents.length, 1);
      expect(res.burstEvents.first.duration.inMinutes, 12);
      expect(res.burstEvents.first.affectedClinicalDays, ['2026-11-30', '2026-12-01', '2026-12-02', '2026-12-03']);
    });
  });
}
