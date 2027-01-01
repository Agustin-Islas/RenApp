import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/providers/providers.dart';
import 'package:frontend_dialysis_record/core/widgets/widgets.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';

Future<bool> showClinicalMetricHistoryDialog(
  BuildContext context, {
  required WidgetRef ref,
  required String patientId,
  required PatientClinicalSummary summary,
  ClinicalMetricType initialMetric = ClinicalMetricType.dryWeight,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (ctx) => _ClinicalMetricHistoryDialog(
      ref: ref,
      patientId: patientId,
      initialSummary: summary,
      initialMetric: initialMetric,
    ),
  );
  return changed == true;
}

class _ClinicalMetricHistoryDialog extends StatefulWidget {
  final WidgetRef ref;
  final String patientId;
  final PatientClinicalSummary initialSummary;
  final ClinicalMetricType initialMetric;

  const _ClinicalMetricHistoryDialog({
    required this.ref,
    required this.patientId,
    required this.initialSummary,
    required this.initialMetric,
  });

  @override
  State<_ClinicalMetricHistoryDialog> createState() =>
      _ClinicalMetricHistoryDialogState();
}

class _ClinicalMetricHistoryDialogState
    extends State<_ClinicalMetricHistoryDialog> {
  late ClinicalMetricType _selectedMetric;
  late PatientClinicalSummary _summary;
  bool _changed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _selectedMetric = widget.initialMetric;
    _summary = widget.initialSummary;
  }

  bool _supportsChart(ClinicalMetricType type) =>
      type == ClinicalMetricType.dryWeight ||
      type == ClinicalMetricType.bloodPressure ||
      type == ClinicalMetricType.pia ||
      type == ClinicalMetricType.ktv;

  Future<void> _deleteEntry(PatientClinicalEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar registro clínico'),
        content: Text(
          '¿Querés eliminar "${entry.formattedValue()}" del ${entry.recordedDate}? '
          'Se recalculará el valor vigente automáticamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final ctrl = widget.ref.read(patientControllerProvider);
      await ctrl.deleteClinicalEntry(
        patientId: widget.patientId,
        entryId: entry.id,
      );
      final updated = await ctrl.getClinicalSummary(
        patientId: widget.patientId,
      );
      if (mounted) {
        setState(() {
          _summary = updated;
          _changed = true;
        });
        AppSnackBar.success(context, 'Registro clínico eliminado');
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(
          context,
          e,
          'No se pudo eliminar el registro.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = _summary.entriesFor(_selectedMetric)
      ..sort((a, b) => b.recordedDate.compareTo(a.recordedDate));
    final chronological = entries.reversed.toList();

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {},
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.panelRadius),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740, maxHeight: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
                child: Row(
                  children: [
                    const Icon(
                      PhosphorIconsRegular.chartLineUp,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Evolución Clínica Longitudinal',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Historial completo y tendencia por variable clínica',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(_changed),
                      icon: const Icon(PhosphorIconsRegular.x),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ClinicalMetricType.values.map((type) {
                      final selected = type == _selectedMetric;
                      final count = _summary.entriesFor(type).length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${type.label} ($count)'),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedMetric = type),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                PhosphorIconsRegular.notebook,
                                size: 42,
                                color: AppColors.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Sin registros históricos de ${_selectedMetric.label}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          if (_supportsChart(_selectedMetric) &&
                              chronological.length >= 2) ...[
                            Container(
                              height: 220,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.outlineVariant,
                                ),
                              ),
                              child: _MetricTrendChart(
                                metricType: _selectedMetric,
                                entries: chronological,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            'Registros cronológicos (${entries.length})',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          ...entries.map((entry) {
                            final dt = DateTime.tryParse(entry.recordedDate);
                            final dateText = dt != null
                                ? DateFormat('dd/MM/yyyy').format(dt)
                                : entry.recordedDate;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.formattedValue(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Fecha: $dateText'
                                          '${(entry.recordedByName ?? '').isNotEmpty ? ' · Cargado por ${entry.recordedByName}' : ''}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar registro',
                                    onPressed: _busy
                                        ? null
                                        : () => _deleteEntry(entry),
                                    icon: const Icon(
                                      PhosphorIconsRegular.trash,
                                      size: 18,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_changed),
                    child: const Text('Cerrar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTrendChart extends StatelessWidget {
  final ClinicalMetricType metricType;
  final List<PatientClinicalEntry> entries;

  const _MetricTrendChart({required this.metricType, required this.entries});

  @override
  Widget build(BuildContext context) {
    final points = entries
        .map((e) {
          final dt = DateTime.tryParse(e.recordedDate);
          if (dt == null || e.primaryValue == null) return null;
          return _MetricPoint(
            date: dt,
            label: DateFormat('dd/MM/yy').format(dt),
            primary: e.primaryValue!,
            secondary: e.secondaryValue,
          );
        })
        .whereType<_MetricPoint>()
        .toList();

    return SfCartesianChart(
      margin: EdgeInsets.zero,
      plotAreaBorderWidth: 0,
      tooltipBehavior: TooltipBehavior(enable: true),
      legend: Legend(
        isVisible: metricType == ClinicalMetricType.bloodPressure,
        position: LegendPosition.bottom,
      ),
      primaryXAxis: CategoryAxis(
        majorGridLines: const MajorGridLines(width: 0),
        labelStyle: const TextStyle(fontSize: 10),
      ),
      primaryYAxis: NumericAxis(
        majorGridLines: MajorGridLines(
          width: 1,
          color: AppColors.outlineVariant.withValues(alpha: 0.6),
          dashArray: const [4, 4],
        ),
        labelStyle: const TextStyle(fontSize: 10),
      ),
      series: <CartesianSeries<_MetricPoint, String>>[
        LineSeries<_MetricPoint, String>(
          name: metricType == ClinicalMetricType.bloodPressure
              ? 'Sistólica'
              : metricType.label,
          dataSource: points,
          xValueMapper: (p, _) => p.label,
          yValueMapper: (p, _) => p.primary,
          color: AppColors.primary,
          width: 2.5,
          markerSettings: const MarkerSettings(isVisible: true),
        ),
        if (metricType == ClinicalMetricType.bloodPressure)
          LineSeries<_MetricPoint, String>(
            name: 'Diastólica',
            dataSource: points,
            xValueMapper: (p, _) => p.label,
            yValueMapper: (p, _) => p.secondary,
            color: AppColors.secondary,
            width: 2.5,
            markerSettings: const MarkerSettings(isVisible: true),
          ),
      ],
    );
  }
}

class _MetricPoint {
  final DateTime date;
  final String label;
  final double primary;
  final double? secondary;

  const _MetricPoint({
    required this.date,
    required this.label,
    required this.primary,
    this.secondary,
  });
}
