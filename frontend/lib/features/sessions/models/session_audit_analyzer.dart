import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

enum AuditTimelinessStatus {
  legacy,
  untracked,
  futureDeclared,
  onTime,
  mildDelay,
  asyncDelayed,
}

class AuditBurstEvent {
  final DateTime windowStart;
  final DateTime windowEnd;
  final Duration duration;
  final int sessionsCount;
  final List<String> affectedClinicalDays;

  const AuditBurstEvent({
    required this.windowStart,
    required this.windowEnd,
    required this.duration,
    required this.sessionsCount,
    required this.affectedClinicalDays,
  });
}

class SessionAuditResult {
  final AuditTimelinessStatus status;
  final Duration? latency;
  final bool inBurst;
  final DateTime? declaredClinical;
  final DateTime? createdClinical;

  const SessionAuditResult({
    required this.status,
    this.latency,
    this.inBurst = false,
    this.declaredClinical,
    this.createdClinical,
  });
}

class AuditMonthlySummary {
  final int totalSessions;
  final int trackedSessions;
  final int onTimeCount;
  final int mildDelayCount;
  final int asyncDelayedCount;
  final int futureDeclaredCount;
  final List<AuditBurstEvent> burstEvents;
  final Set<String> daysWithAuditAlert;
  final Map<String, SessionAuditResult> bySessionId;

  const AuditMonthlySummary({
    required this.totalSessions,
    required this.trackedSessions,
    required this.onTimeCount,
    required this.mildDelayCount,
    required this.asyncDelayedCount,
    required this.futureDeclaredCount,
    required this.burstEvents,
    required this.daysWithAuditAlert,
    required this.bySessionId,
  });

  double get timelyWithin24hRate => trackedSessions > 0
      ? (onTimeCount + mildDelayCount) / trackedSessions
      : 1.0;

  bool get hasRelevantDeviations =>
      asyncDelayedCount > 0 ||
      futureDeclaredCount > 0 ||
      burstEvents.isNotEmpty;
}

abstract final class SessionAuditAnalyzer {
  static const Duration clinicalUtcOffset = Duration(hours: -3);
  static const Duration burstMaxSpan = Duration(minutes: 10);
  static const int burstMinDistinctDays = 3;

  static AuditMonthlySummary analyze({
    required DateTime month,
    required List<SessionDto> monthSessions,
    List<SessionDto> boundarySessions = const [],
  }) {
    final allForBurst = <String, SessionDto>{};
    for (final s in [...boundarySessions, ...monthSessions]) {
      final id = s.id;
      if (id != null && id.isNotEmpty) {
        allForBurst[id] = s;
      }
    }

    final burstSessionIds = <String>{};
    final burstEvents = _detectBursts(
      allForBurst.values.toList(),
      month: month,
      burstSessionIdsOut: burstSessionIds,
    );

    int onTime = 0;
    int mildDelay = 0;
    int asyncDelayed = 0;
    int futureDeclared = 0;
    int tracked = 0;
    final daysWithAlert = <String>{};
    final bySessionId = <String, SessionAuditResult>{};

    for (final s in monthSessions) {
      final id = s.id;
      final inBurst = id != null && burstSessionIds.contains(id);
      final parsedCreatedUtc = _parseCreatedUtc(s.createdAt);

      if (parsedCreatedUtc == null) {
        if (id != null) {
          bySessionId[id] = SessionAuditResult(
            status: AuditTimelinessStatus.legacy,
            inBurst: inBurst,
          );
        }
        continue;
      }

      final declaredClinical = _parseDeclaredClinical(s.date, s.hour);
      if (id == null || declaredClinical == null) {
        if (id != null) {
          bySessionId[id] = SessionAuditResult(
            status: AuditTimelinessStatus.untracked,
            inBurst: inBurst,
          );
        }
        continue;
      }

      tracked++;
      final createdClinical = _toClinicalClock(parsedCreatedUtc);
      final delta = createdClinical.difference(declaredClinical);
      final AuditTimelinessStatus status;
      if (delta.inMinutes < -15) {
        status = AuditTimelinessStatus.futureDeclared;
        futureDeclared++;
      } else if (delta.inMinutes <= 6 * 60) {
        status = AuditTimelinessStatus.onTime;
        onTime++;
      } else if (delta.inMinutes <= 24 * 60) {
        status = AuditTimelinessStatus.mildDelay;
        mildDelay++;
      } else {
        status = AuditTimelinessStatus.asyncDelayed;
        asyncDelayed++;
      }

      if (status == AuditTimelinessStatus.asyncDelayed ||
          status == AuditTimelinessStatus.futureDeclared ||
          inBurst) {
        final dayKey = s.effectiveDate;
        if (dayKey != null && dayKey.isNotEmpty) {
          daysWithAlert.add(dayKey);
        }
      }

      bySessionId[id] = SessionAuditResult(
        status: status,
        latency: delta,
        inBurst: inBurst,
        declaredClinical: declaredClinical,
        createdClinical: createdClinical,
      );
    }

    return AuditMonthlySummary(
      totalSessions: monthSessions.length,
      trackedSessions: tracked,
      onTimeCount: onTime,
      mildDelayCount: mildDelay,
      asyncDelayedCount: asyncDelayed,
      futureDeclaredCount: futureDeclared,
      burstEvents: burstEvents,
      daysWithAuditAlert: daysWithAlert,
      bySessionId: bySessionId,
    );
  }

  static DateTime? _parseCreatedUtc(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toUtc();
  }

  static DateTime _toClinicalClock(DateTime utc) {
    final shifted = utc.add(clinicalUtcOffset);
    return DateTime.utc(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
    );
  }

  /// Construye siempre con `date` (fecha calendario real) + `hour` para no
  /// introducir un desfase de 24h en turnos trasnoche (00:00-01:59 AM).
  static DateTime? _parseDeclaredClinical(String? dateStr, String? hourStr) {
    if (dateStr == null || hourStr == null) return null;
    final date = DateTime.tryParse(dateStr.trim());
    if (date == null) return null;

    final parts = hourStr.trim().split(':');
    if (parts.length < 2) return null;
    final hh = int.tryParse(parts[0]);
    final mm = int.tryParse(parts[1]);
    final ss = parts.length >= 3 ? (int.tryParse(parts[2]) ?? 0) : 0;
    if (hh == null || mm == null || hh < 0 || hh > 23 || mm < 0 || mm > 59) {
      return null;
    }

    return DateTime.utc(date.year, date.month, date.day, hh, mm, ss);
  }

  static List<AuditBurstEvent> _detectBursts(
    List<SessionDto> sessions, {
    required DateTime month,
    required Set<String> burstSessionIdsOut,
  }) {
    final candidates = <_BurstNode>[];
    for (final s in sessions) {
      final id = s.id;
      final createdUtc = _parseCreatedUtc(s.createdAt);
      final day = s.effectiveDate;
      if (id == null || createdUtc == null || day == null || day.isEmpty) {
        continue;
      }
      candidates.add(
        _BurstNode(
          id: id,
          createdClinical: _toClinicalClock(createdUtc),
          effectiveDate: day,
        ),
      );
    }

    if (candidates.length < burstMinDistinctDays) return const [];
    candidates.sort((a, b) => a.createdClinical.compareTo(b.createdClinical));

    final rawIntervals = <({int start, int end})>[];
    int right = 0;
    for (int left = 0; left < candidates.length; left++) {
      if (right < left) right = left;
      while (right + 1 < candidates.length &&
          candidates[right + 1].createdClinical.difference(
                candidates[left].createdClinical,
              ) <=
              burstMaxSpan) {
        right++;
      }

      final distinctDays = <String>{};
      for (int k = left; k <= right; k++) {
        distinctDays.add(candidates[k].effectiveDate);
      }
      if (distinctDays.length >= burstMinDistinctDays) {
        rawIntervals.add((start: left, end: right));
      }
    }

    if (rawIntervals.isEmpty) return const [];

    // Interval Merge
    final merged = <({int start, int end})>[];
    var current = rawIntervals.first;
    for (int i = 1; i < rawIntervals.length; i++) {
      final next = rawIntervals[i];
      if (next.start <= current.end) {
        current = (
          start: current.start,
          end: next.end > current.end ? next.end : current.end,
        );
      } else {
        merged.add(current);
        current = next;
      }
    }
    merged.add(current);

    final events = <AuditBurstEvent>[];
    for (final interval in merged) {
      final slice = candidates.sublist(interval.start, interval.end + 1);
      final days = slice.map((e) => e.effectiveDate).toSet().toList()..sort();
      final touchesMonth = slice.any(
        (n) =>
            (n.createdClinical.year == month.year &&
                n.createdClinical.month == month.month) ||
            _dateMatchesMonth(n.effectiveDate, month),
      );
      if (!touchesMonth) continue;

      for (final n in slice) {
        burstSessionIdsOut.add(n.id);
      }

      final start = slice.first.createdClinical;
      final end = slice.last.createdClinical;
      events.add(
        AuditBurstEvent(
          windowStart: start,
          windowEnd: end,
          duration: end.difference(start),
          sessionsCount: slice.length,
          affectedClinicalDays: days,
        ),
      );
    }

    return events;
  }

  static bool _dateMatchesMonth(String isoDate, DateTime month) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return false;
    return parsed.year == month.year && parsed.month == month.month;
  }
}

class _BurstNode {
  final String id;
  final DateTime createdClinical;
  final String effectiveDate;

  const _BurstNode({
    required this.id,
    required this.createdClinical,
    required this.effectiveDate,
  });
}
