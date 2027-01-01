import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/features/auth/models/me_response.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';

class ClinicalBaselineHeaderBanner extends StatelessWidget {
  final MeResponse? patient;
  final AsyncValue<PatientClinicalSummary> summaryAsync;
  final DateTime selectedMonth;
  final VoidCallback onEditBaseline;
  final VoidCallback onViewEvolution;
  final ValueChanged<ClinicalMetricType> onMetricTap;

  const ClinicalBaselineHeaderBanner({
    super.key,
    required this.patient,
    required this.summaryAsync,
    required this.selectedMonth,
    required this.onEditBaseline,
    required this.onViewEvolution,
    required this.onMetricTap,
  });

  String _initials(MeResponse? p) {
    final n = (p?.name ?? '').trim();
    final s = (p?.surname ?? '').trim();
    final first = n.isNotEmpty ? n[0] : '';
    final last = s.isNotEmpty ? s[0] : '';
    final combined = '$first$last'.toUpperCase();
    return combined.isEmpty ? 'P' : combined;
  }

  String _fullName(MeResponse? p) {
    final full = '${p?.name ?? ''} ${p?.surname ?? ''}'.trim();
    return full.isEmpty ? 'Paciente' : full;
  }

  int? _fallbackAge(MeResponse? p) {
    final raw = p?.dateOfBirth;
    if (raw == null) return null;
    final dob = DateTime.tryParse(raw);
    if (dob == null) return null;
    final ref = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
    if (dob.isAfter(ref)) return null;
    var age = ref.year - dob.year;
    if (ref.month < dob.month || (ref.month == dob.month && ref.day < dob.day)) {
      age--;
    }
    return age;
  }

  String _monthTitle() {
    final text = DateFormat('MMM yyyy', 'es').format(selectedMonth);
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  String _shortDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd/MM/yy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = summaryAsync.valueOrNull;
    final ageYears = summary?.ageYears ?? _fallbackAge(patient);
    final brand = summary?.bagBrand ?? patient?.bagBrand ?? BagBrand.nefra;
    final isLoading = summaryAsync.isLoading && summary == null;

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(color: AppColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 720;
                final identityRow = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: Text(
                        _initials(patient),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _fullName(patient),
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSurface,
                                    ),
                              ),
                              if (ageYears != null)
                                _HeaderTag(
                                  label: '$ageYears años',
                                  backgroundColor: AppColors.surfaceContainer,
                                  foregroundColor: AppColors.onSurfaceVariant,
                                ),
                              _HeaderTag(
                                label:
                                    'Esquema: ${brand.displayName} (${brand.summaryLabel})',
                                backgroundColor: AppColors.secondaryContainer
                                    .withValues(alpha: 0.45),
                                foregroundColor: AppColors.onSecondaryContainer,
                                icon: PhosphorIconsRegular.drop,
                              ),
                              Tooltip(
                                message:
                                    'Ficha retrospectiva vigente hasta el último día de ${_monthTitle()}.',
                                child: _HeaderTag(
                                  label: 'Vigencia ${_monthTitle()}',
                                  backgroundColor: AppColors.primaryContainer
                                      .withValues(alpha: 0.55),
                                  foregroundColor: AppColors.onPrimaryContainer,
                                  icon: PhosphorIconsRegular.clockCounterClockwise,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: AppSpacing.md,
                            runSpacing: 2,
                            children: [
                              if ((patient?.dni ?? '').isNotEmpty)
                                Text(
                                  'DNI ${patient!.dni}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                ),
                              if ((patient?.email ?? '').isNotEmpty)
                                Text(
                                  patient!.email!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final actions = Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onViewEvolution,
                      icon: const Icon(PhosphorIconsRegular.chartLineUp, size: 17),
                      label: const Text('Evolución'),
                    ),
                    FilledButton.icon(
                      onPressed: onEditBaseline,
                      icon: const Icon(PhosphorIconsRegular.notePencil, size: 17),
                      label: const Text('Cargar control / Ficha'),
                    ),
                  ],
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      identityRow,
                      const SizedBox(height: AppSpacing.md),
                      actions,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: identityRow),
                    const SizedBox(width: AppSpacing.md),
                    actions,
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.md),
            if (isLoading)
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: const [
                  _LoadingMetricSkeleton(label: 'Peso seco'),
                  _LoadingMetricSkeleton(label: 'Presión Arterial'),
                  _LoadingMetricSkeleton(label: 'Meta UF'),
                  _LoadingMetricSkeleton(label: 'PIA'),
                  _LoadingMetricSkeleton(label: 'Último Kt/V'),
                  _LoadingMetricSkeleton(label: 'Último PET'),
                ],
              )
            else if (summaryAsync.hasError && summary == null)
              Row(
                children: [
                  const Icon(
                    PhosphorIconsRegular.warningCircle,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'No se pudo cargar la ficha clínica basal.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              )
            else
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.scales,
                    label: 'Peso seco',
                    entry: summary?.snapshot[ClinicalMetricType.dryWeight],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.dryWeight),
                  ),
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.heartbeat,
                    label: 'Presión Arterial',
                    entry: summary?.snapshot[ClinicalMetricType.bloodPressure],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.bloodPressure),
                  ),
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.target,
                    label: 'Meta UF',
                    entry: summary?.snapshot[ClinicalMetricType.targetDailyUf],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.targetDailyUf),
                  ),
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.gauge,
                    label: 'PIA',
                    entry: summary?.snapshot[ClinicalMetricType.pia],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.pia),
                  ),
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.flask,
                    label: 'Kt/V',
                    entry: summary?.snapshot[ClinicalMetricType.ktv],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.ktv),
                  ),
                  _BaselineMetricChip(
                    icon: PhosphorIconsRegular.chartBar,
                    label: 'PET',
                    entry: summary?.snapshot[ClinicalMetricType.pet],
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.pet),
                  ),
                  _CompositeEventChip(
                    icon: PhosphorIconsRegular.syringe,
                    label: 'Catéter / Extensor',
                    primaryDate: summary
                        ?.snapshot[ClinicalMetricType.catheterPlacement]
                        ?.recordedDate,
                    secondaryDate: summary
                        ?.snapshot[ClinicalMetricType.extensorChange]
                        ?.recordedDate,
                    primaryPrefix: 'Cat',
                    secondaryPrefix: 'Ext',
                    dateFormatter: _shortDate,
                    onTap: () =>
                        onMetricTap(ClinicalMetricType.catheterPlacement),
                  ),
                  _CompositeEventChip(
                    icon: PhosphorIconsRegular.shieldWarning,
                    label: 'Peritonitis / Tunelitis',
                    primaryDate: summary
                        ?.snapshot[ClinicalMetricType.peritonitis]
                        ?.recordedDate,
                    secondaryDate: summary
                        ?.snapshot[ClinicalMetricType.tunnelitis]
                        ?.recordedDate,
                    primaryPrefix: 'Perit',
                    secondaryPrefix: 'Tunel',
                    highlightAlert:
                        summary?.snapshot[ClinicalMetricType.peritonitis] !=
                            null ||
                        summary?.snapshot[ClinicalMetricType.tunnelitis] != null,
                    dateFormatter: _shortDate,
                    onTap: () => onMetricTap(ClinicalMetricType.peritonitis),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderTag extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  const _HeaderTag({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _BaselineMetricChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final PatientClinicalEntry? entry;
  final String Function(String?) dateFormatter;
  final VoidCallback onTap;

  const _BaselineMetricChip({
    required this.icon,
    required this.label,
    required this.entry,
    required this.dateFormatter,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = entry != null;
    final dateText = dateFormatter(entry?.recordedDate);

    return Material(
      color: hasValue ? AppColors.surfaceContainerLow : AppColors.surfaceDim,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasValue
                  ? AppColors.primary.withValues(alpha: 0.22)
                  : AppColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: hasValue
                    ? AppColors.primary
                    : AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hasValue ? entry!.formattedValue() : 'Sin registro',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: hasValue
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: hasValue
                              ? AppColors.onSurface
                              : AppColors.onSurfaceVariant,
                        ),
                      ),
                      if (dateText.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Text(
                          '($dateText)',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(
                PhosphorIconsRegular.caretRight,
                size: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompositeEventChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? primaryDate;
  final String? secondaryDate;
  final String primaryPrefix;
  final String secondaryPrefix;
  final bool highlightAlert;
  final String Function(String?) dateFormatter;
  final VoidCallback onTap;

  const _CompositeEventChip({
    required this.icon,
    required this.label,
    required this.primaryDate,
    required this.secondaryDate,
    required this.primaryPrefix,
    required this.secondaryPrefix,
    this.highlightAlert = false,
    required this.dateFormatter,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (primaryDate != null && primaryDate!.isNotEmpty)
        '$primaryPrefix ${dateFormatter(primaryDate)}',
      if (secondaryDate != null && secondaryDate!.isNotEmpty)
        '$secondaryPrefix ${dateFormatter(secondaryDate)}',
    ];
    final hasAny = parts.isNotEmpty;
    final accent = highlightAlert && hasAny
        ? AppColors.warning
        : (hasAny ? AppColors.primary : AppColors.onSurfaceVariant);

    return Material(
      color: highlightAlert && hasAny
          ? AppColors.warningContainer.withValues(alpha: 0.25)
          : AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlightAlert && hasAny
                  ? AppColors.warning.withValues(alpha: 0.45)
                  : AppColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 7),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    hasAny ? parts.join(' · ') : 'Sin registro',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: hasAny ? FontWeight.w700 : FontWeight.w500,
                      color: hasAny
                          ? AppColors.onSurface
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(
                PhosphorIconsRegular.caretRight,
                size: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingMetricSkeleton extends StatelessWidget {
  final String label;

  const _LoadingMetricSkeleton({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 64,
            height: 12,
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}
