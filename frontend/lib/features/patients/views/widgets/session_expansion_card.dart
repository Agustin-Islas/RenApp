import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_audit_analyzer.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/core/utils/concentration_formatter.dart';

class SessionExpansionCard extends StatelessWidget {
  final SessionDto session;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool showAuditInfo;
  final SessionAuditResult? auditResult;

  const SessionExpansionCard({
    super.key,
    required this.session,
    this.onEdit,
    this.onDelete,
    this.showAuditInfo = false,
    this.auditResult,
  });

  @override
  Widget build(BuildContext context) {
    final title = _formatHour(session.hour);
    final partial = session.partial ?? 0;
    final hasObservation = (session.observations ?? '').trim().isNotEmpty;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: _getConcentrationColor(session.concentration),
              width: 6.0,
            ),
          ),
        ),
        child: ExpansionTile(
        shape: const Border(), // Removes top/bottom border when expanded
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                PhosphorIconsRegular.clock,
                color: scheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (session.isNightShift)
                    Tooltip(
                      message: 'Registrado el ${_formatDate(session.date)} a las $title',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.amber.shade700,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsRegular.moon,
                              size: 12,
                              color: Colors.amber.shade800,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Noche',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (hasObservation)
                    Icon(
                      PhosphorIconsRegular.note,
                      size: 16,
                      color: scheme.primary,
                    ),
                ],
              ),
            ),
          ],
        ),
        trailing: _BalancePill(balance: partial),
        children: [
          if (session.isNightShift) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.moon,
                    size: 16,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Realizado en la madrugada del ${_formatDate(session.date)}.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => _showNightShiftHelpDialog(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(6.0),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        PhosphorIconsRegular.question,
                        color: Colors.amber.shade900,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          _DetailRow(label: 'Cambio', value: _bag(session.bag)),
          _DetailRow(
            label: 'Concentracion',
            value: _conc(session.concentration),
          ),
          const Divider(height: 20),
          _DetailRow(label: 'Drenaje', value: _ml(session.drainage)),
          _DetailRow(label: 'Infusion', value: _ml(session.infusion)),
          _DetailRow(label: 'Parcial', value: _ml(session.partial)),
          if ((session.observations ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Observaciones',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(session.observations!),
            ),
          ],
          if (showAuditInfo && _hasAuditMetadata()) ...[
            const SizedBox(height: 10),
            _AuditMetadataLine(
              auditResult: auditResult,
              updatedAtRaw: session.updatedAt,
            ),
          ],
          if (onEdit != null || onDelete != null) ...[
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onEdit != null)
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(PhosphorIconsRegular.pencilSimple),
                    label: const Text('Editar'),
                  ),
                if (onDelete != null)
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(PhosphorIconsRegular.trash),
                    label: const Text('Eliminar'),
                  ),
              ],
            ),
          ],
        ],
      ),
      ),
    );
  }

  String _formatHour(String? hour) {
    if (hour == null || hour.trim().isEmpty) return 'Cambio';
    return hour.length >= 5 ? hour.substring(0, 5) : hour;
  }

  String _ml(int? v) => v == null ? '-' : '$v ml';

  String _bag(int? bag) => bag == null ? '-' : '$bag';

  String _conc(double? c) {
    if (c == null) return '-';
    return '${formatConcentrationValue(c)}%';
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    final parts = dateStr.split(RegExp(r'[-/]'));
    if (parts.length == 3 && parts[0].length == 4) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return dateStr;
  }

  Color _getConcentrationColor(double? c) {
    return BagBrandCatalog.semanticColorForConcentration(c) ??
        Colors.grey.shade400;
  }

  bool _hasAuditMetadata() {
    return auditResult?.createdClinical != null ||
        (session.updatedAt != null && session.updatedAt!.trim().isNotEmpty);
  }

  void _showNightShiftHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.nightlight_round, color: Colors.amber.shade800),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Recambios Nocturnos',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Text(
            'Su médico necesita ver todos los recambios que usted realiza en su día antes de ir a dormir como un solo "bloque" (su Jornada Clínica).\n\n'
            'Si usted realiza su último recambio a la madrugada (por ejemplo, a las 01:30 AM, antes del corte de las 02:00 AM), el sistema sabrá automáticamente que pertenece a su día anterior y lo guardará ordenado junto con el resto de los cambios de ese día.\n\n'
            'Usted solo asegúrese de seleccionar el día que siente que está cerrando e ingresar la hora real del reloj. Nosotros nos encargamos del resto.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  final int balance;

  const _BalancePill({required this.balance});

  @override
  Widget build(BuildContext context) {
    final text = balance >= 0 ? '+$balance' : '$balance';
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Parcial: $text ml',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _AuditMetadataLine extends StatelessWidget {
  final SessionAuditResult? auditResult;
  final String? updatedAtRaw;

  const _AuditMetadataLine({this.auditResult, this.updatedAtRaw});

  String _fmtDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final created = auditResult?.createdClinical;
    final parsedUpdated = updatedAtRaw == null
        ? null
        : DateTime.tryParse(updatedAtRaw!)
            ?.toUtc()
            .add(SessionAuditAnalyzer.clinicalUtcOffset);

    final parts = <String>[
      if (created != null) 'Registrado en app: ${_fmtDateTime(created)}',
      if (parsedUpdated != null) 'Editado: ${_fmtDateTime(parsedUpdated)}',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        parts.join(' · '),
        style: TextStyle(
          fontSize: 11,
          color: scheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}
