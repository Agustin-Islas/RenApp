import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_audit_analyzer.dart';

Future<void> showTemporalAuditModal(
  BuildContext context, {
  required AuditMonthlySummary summary,
  required ValueChanged<String> onDayChipTapped,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _TemporalAuditDialog(
      summary: summary,
      onDayChipTapped: (isoDay) {
        Navigator.of(ctx).pop();
        onDayChipTapped(isoDay);
      },
    ),
  );
}

class _TemporalAuditDialog extends StatelessWidget {
  final AuditMonthlySummary summary;
  final ValueChanged<String> onDayChipTapped;

  const _TemporalAuditDialog({
    required this.summary,
    required this.onDayChipTapped,
  });

  String _pct(int count, int total) {
    if (total <= 0) return '0%';
    return '${((count / total) * 100).round()}%';
  }

  String _formatDateTime(DateTime dt) =>
      DateFormat('dd/MM HH:mm').format(dt);

  String _formatDayLabel(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd/MM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final tracked = summary.trackedSessions;
    final legacyCount = summary.totalSessions - tracked;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.panelRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
              child: Row(
                children: [
                  const Icon(
                    PhosphorIconsRegular.clockClockwise,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auditoría Temporal del Mes',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Comparación entre horario declarado del cambio e ingreso real en el servidor (UTC-3).',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(PhosphorIconsRegular.x),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _AuditStatCard(
                        title: 'En tiempo (≤ 6 h)',
                        count: summary.onTimeCount,
                        pct: _pct(summary.onTimeCount, tracked),
                        color: AppColors.success,
                      ),
                      _AuditStatCard(
                        title: 'Diferido leve (6-24 h)',
                        count: summary.mildDelayCount,
                        pct: _pct(summary.mildDelayCount, tracked),
                        color: AppColors.primary,
                      ),
                      _AuditStatCard(
                        title: 'Asincrónico (> 24 h)',
                        count: summary.asyncDelayedCount,
                        pct: _pct(summary.asyncDelayedCount, tracked),
                        color: AppColors.warning,
                      ),
                      _AuditStatCard(
                        title: 'Hora futura declarada',
                        count: summary.futureDeclaredCount,
                        pct: _pct(summary.futureDeclaredCount, tracked),
                        color: AppColors.error,
                      ),
                    ],
                  ),
                  if (legacyCount > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      '$legacyCount registro(s) previos a la habilitación de auditoría sin marca temporal de creación.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'Eventos de carga en bloque detectados (${summary.burstEvents.length})',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tocá un día afectado para expandir el historial y posicionarte en la jornada.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (summary.burstEvents.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.successContainer.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            PhosphorIconsRegular.checkCircle,
                            color: AppColors.success,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No se detectaron ráfagas de carga retroactiva en este mes.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...summary.burstEvents.map((AuditBurstEvent burst) {
                      final mins = burst.duration.inMinutes;
                      final spanLabel = mins <= 1
                          ? '< 1 min'
                          : '$mins min';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.warningContainer.withValues(
                            alpha: 0.25,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  PhosphorIconsRegular.lightning,
                                  size: 16,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${_formatDateTime(burst.windowStart)} – ${DateFormat('HH:mm').format(burst.windowEnd)} ($spanLabel)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${burst.sessionsCount} sesiones',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: burst.affectedClinicalDays
                                  .map(
                                    (iso) => ActionChip(
                                      avatar: const Icon(
                                        PhosphorIconsRegular.calendarCheck,
                                        size: 14,
                                      ),
                                      label: Text(_formatDayLabel(iso)),
                                      onPressed: () => onDayChipTapped(iso),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: const Text(
                      'Criterio clínico: se marca ráfaga cuando se cargan ≥ 3 días clínicos distintos en intervalos consecutivos ≤ 10 minutos (incluyendo ±3 días limítrofes de mes). Las ediciones explícitas posteriores muestran su última modificación en la tarjeta de la sesión.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditStatCard extends StatelessWidget {
  final String title;
  final int count;
  final String pct;
  final Color color;

  const _AuditStatCard({
    required this.title,
    required this.count,
    required this.pct,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                pct,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
