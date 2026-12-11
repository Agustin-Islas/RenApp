import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

class GlucoseConcentrationStats {
  final double concentration;
  final int bagCount;
  final int pairedCount;
  final int? avgYieldMl;

  const GlucoseConcentrationStats({
    required this.concentration,
    required this.bagCount,
    required this.pairedCount,
    required this.avgYieldMl,
  });
}

class GlucoseLoadSummary {
  final int totalBags;
  final List<GlucoseConcentrationStats> items;

  const GlucoseLoadSummary({
    required this.totalBags,
    required this.items,
  });
}

/// Calcula la distribución de concentraciones de dextrosa y su rendimiento
/// osmótico real en DPCA emparejando cada bolsa infundida `i` con el drenaje
/// del cambio cronológicamente inmediato siguiente `i + 1`:
/// `rendimiento(i) = infusion(i) - drainage(i + 1)`.
class GlucoseLoadCalculator {
  static const Duration defaultMaxGap = Duration(hours: 24);

  static GlucoseLoadSummary calculate({
    required DateTime month,
    required List<SessionDto> sessions,
    List<SessionDto> carryoverSessions = const [],
    Duration maxGap = defaultMaxGap,
  }) {
    final Map<String, SessionDto> byId = {};
    final List<SessionDto> combined = [];

    for (final s in [...sessions, ...carryoverSessions]) {
      final id = s.id;
      if (id != null && id.isNotEmpty) {
        if (byId.containsKey(id)) continue;
        byId[id] = s;
      }
      combined.add(s);
    }

    final sorted = List<SessionDto>.from(combined)
      ..sort((a, b) {
        final tsA = parseSessionTimestamp(a.date, a.hour);
        final tsB = parseSessionTimestamp(b.date, b.hour);
        if (tsA == null && tsB == null) return 0;
        if (tsA == null) return 1;
        if (tsB == null) return -1;
        return tsA.compareTo(tsB);
      });

    final Map<double, int> counts = {};
    final Map<double, int> yieldSums = {};
    final Map<double, int> yieldCounts = {};

    for (int i = 0; i < sorted.length; i++) {
      final current = sorted[i];
      if (!_isInMonth(current, month)) continue;

      final conc = current.concentration;
      if (conc == null) continue;

      counts[conc] = (counts[conc] ?? 0) + 1;

      if (i + 1 >= sorted.length) continue;
      final next = sorted[i + 1];

      final infusion = current.infusion;
      final nextDrainage = next.drainage;
      if (infusion == null || nextDrainage == null) continue;

      final tsCurrent = parseSessionTimestamp(current.date, current.hour);
      final tsNext = parseSessionTimestamp(next.date, next.hour);
      if (tsCurrent == null || tsNext == null) continue;

      final gap = tsNext.difference(tsCurrent);
      if (gap.isNegative || gap > maxGap) continue;

      final yieldMl = infusion - nextDrainage;
      yieldSums[conc] = (yieldSums[conc] ?? 0) + yieldMl;
      yieldCounts[conc] = (yieldCounts[conc] ?? 0) + 1;
    }

    final sortedEntries = counts.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    final int totalBags = counts.values.fold(0, (sum, count) => sum + count);
    final items = sortedEntries.map((entry) {
      final validCount = yieldCounts[entry.key] ?? 0;
      final avgYieldMl = validCount > 0
          ? (yieldSums[entry.key]! / validCount).round()
          : null;
      return GlucoseConcentrationStats(
        concentration: entry.key,
        bagCount: entry.value,
        pairedCount: validCount,
        avgYieldMl: avgYieldMl,
      );
    }).toList();

    return GlucoseLoadSummary(totalBags: totalBags, items: items);
  }

  static bool _isInMonth(SessionDto session, DateTime month) {
    final effective = session.effectiveDate;
    if (effective == null) return false;
    final parsed = DateTime.tryParse(effective);
    if (parsed == null) return false;
    return parsed.year == month.year && parsed.month == month.month;
  }

  static DateTime? parseSessionTimestamp(String? dateStr, String? hourStr) {
    if (dateStr == null) return null;
    final d = DateTime.tryParse(dateStr);
    if (d == null) return null;
    if (hourStr == null || hourStr.trim().isEmpty) {
      return DateTime(d.year, d.month, d.day);
    }
    final parts = hourStr.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0;
    final m = parts.length >= 2 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final sec = parts.length >= 3 ? (int.tryParse(parts[2]) ?? 0) : 0;
    return DateTime(d.year, d.month, d.day, h, m, sec);
  }
}
