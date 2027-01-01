import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/core/providers/providers.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';


import 'package:frontend_dialysis_record/features/auth/models/me_response.dart';
import 'package:frontend_dialysis_record/features/doctors/providers/doctor_providers.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/clinical_baseline_editor_dialog.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/clinical_baseline_header_banner.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/clinical_metric_history_dialog.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/observations_timeline_panel.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/temporal_audit_modal.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';
import 'package:frontend_dialysis_record/features/patients/providers/patient_providers.dart';
import 'package:frontend_dialysis_record/features/patients/views/widgets/session_expansion_card.dart';
import 'package:frontend_dialysis_record/features/reports/custom_range_dialysis_pdf_service.dart';
import 'package:frontend_dialysis_record/features/reports/monthly_dialysis_pdf_service.dart';
import 'package:frontend_dialysis_record/features/reports/widgets/report_date_range_sheet.dart';
import 'package:frontend_dialysis_record/features/sessions/models/custom_range_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/glucose_load_calculator.dart';
import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_audit_analyzer.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';
import 'package:frontend_dialysis_record/features/sessions/models/tricolor_daily_balance_analyzer.dart';
import 'package:frontend_dialysis_record/features/sessions/views/widgets/day_session_group_title.dart';
import 'package:frontend_dialysis_record/core/widgets/widgets.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/core/utils/concentration_formatter.dart';

class PatientDetailForDoctorScreen extends ConsumerStatefulWidget {
  final String patientId;

  const PatientDetailForDoctorScreen({super.key, required this.patientId});

  @override
  ConsumerState<PatientDetailForDoctorScreen> createState() =>
      _PatientDetailForDoctorScreenState();
}

class _PatientDetailForDoctorScreenState
    extends ConsumerState<PatientDetailForDoctorScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _generatingPdf = false;
  bool _isHistoryExpanded = false;
  String? _pendingScrollIsoDay;
  int _selectedChartIndex = 0; // 0 for UF, 1 for Glucosa
  List<SessionDto>? _lastGroupedSource;
  Map<String, List<SessionDto>> _cachedGrouped = const {};
  final ItemScrollController _itemScrollController = ItemScrollController();
  final Map<int, ExpansibleController> _tileControllers = {};
  final DateFormat _monthFormat = DateFormat('MMMM yyyy', 'es');
  final DateFormat _dayFormat = DateFormat('EEEE dd/MM', 'es');
  final MonthlyDialysisPdfService _pdfService = MonthlyDialysisPdfService();
  final CustomRangeDialysisPdfService _customRangePdfService =
      CustomRangeDialysisPdfService();

  DateTime get _asOfDate =>
      DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  void _changeMonth(int delta) {
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    final currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
    if (next.isAfter(currentMonth)) return;

    setState(() => _selectedMonth = next);
  }

  Future<void> _pickMonth() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthYearPickerDialog(
        initialDate: _selectedMonth,
        firstDate: DateTime(2020, 1),
        lastDate: DateTime.now(),
      ),
    );
    if (picked != null) {
      setState(() => _selectedMonth = DateTime(picked.year, picked.month));
    }
  }

  Future<void> _generatePdf(
    MeResponse patient,
    List<SessionDto> sessions,
  ) async {
    setState(() => _generatingPdf = true);
    try {
      final summary = MonthlyUltrafiltrationCalculator.calculate(
        month: _selectedMonth,
        sessions: sessions,
      );
      final bytes = await _pdfService.buildMonthlyReport(
        patient: patient,
        month: _selectedMonth,
        sessions: sessions,
        summary: summary,
      );
      final fileName =
          'reporte_${_selectedMonth.month.toString().padLeft(2, '0')}_${_selectedMonth.year}.pdf';
      await _pdfService.download(bytes, fileName);
      if (mounted) AppSnackBar.success(context, 'PDF generado');
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(context, e, 'No se pudo generar el PDF.');
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  Future<void> _generateCustomRangePdf(MeResponse patient) async {
    final range = await showReportDateRangeSheet(context);
    if (range == null || !mounted) return;

    setState(() => _generatingPdf = true);
    try {
      final patientCtrl = ref.read(patientControllerProvider);
      final sessions = await patientCtrl.getSessionsByDateRange(
        patientId: widget.patientId,
        startDate: range.start,
        endDate: range.end,
      );

      final summary = CustomRangeUltrafiltrationCalculator.calculate(
        startDate: range.start,
        endDate: range.end,
        sessions: sessions,
      );

      final bytes = await _customRangePdfService.buildCustomRangeReport(
        patient: patient,
        startDate: range.start,
        endDate: range.end,
        sessions: sessions,
        summary: summary,
      );

      final DateFormat dayMonth = DateFormat('dd_MM');
      final DateFormat dayMonthYear = DateFormat('dd_MM_yyyy');
      final fileName =
          'reporte_${dayMonth.format(range.start)}_${dayMonthYear.format(range.end)}.pdf';

      await _customRangePdfService.download(bytes, fileName);
      if (mounted) AppSnackBar.success(context, 'PDF del rango generado');
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(
          context,
          e,
          'No se pudo generar el PDF del rango seleccionado.',
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  Map<String, List<SessionDto>> _groupByDayCached(List<SessionDto> sessions) {
    if (identical(_lastGroupedSource, sessions)) return _cachedGrouped;
    _lastGroupedSource = sessions;
    _cachedGrouped = _groupByDay(sessions);
    return _cachedGrouped;
  }

  void _requestJumpToDay(String isoDay) {
    setState(() {
      _isHistoryExpanded = true;
      _pendingScrollIsoDay = isoDay;
    });
  }

  void _schedulePendingDayScroll({
    required List<MapEntry<String, List<SessionDto>>> dayEntries,
    required int sessionStartIndex,
    required int totalItemsCount,
  }) {
    final targetIso = _pendingScrollIsoDay;
    if (targetIso == null || !_isHistoryExpanded) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pendingScrollIsoDay = null;
      final entryIndex = dayEntries.indexWhere((e) => e.key == targetIso);
      if (entryIndex == -1) return;
      final listIndex = sessionStartIndex + entryIndex;
      if (listIndex >= totalItemsCount || !_itemScrollController.isAttached) {
        return;
      }
      _itemScrollController.scrollTo(
        index: listIndex,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
      Future.delayed(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        final controller = _tileControllers[entryIndex];
        if (controller != null && !controller.isExpanded) {
          controller.expand();
        }
      });
    });
  }

  Future<void> _openClinicalEditor(
    MeResponse patient,
    PatientClinicalSummary? summary, {
    int initialTab = 0,
  }) async {
    final saved = await showClinicalBaselineEditorDialog(
      context,
      ref: ref,
      patientId: widget.patientId,
      initialSummary: summary,
      initialBrand: patient.bagBrand,
      suggestedDate: _asOfDate,
      initialTabIndex: initialTab,
    );
    if (saved && mounted) {
      ref.invalidate(patientClinicalSummaryProvider);
      ref.invalidate(doctorPatientsProvider);
    }
  }

  Future<void> _openMetricEvolution(
    MeResponse patient,
    PatientClinicalSummary? currentSummary,
    ClinicalMetricType initialMetric,
  ) async {
    try {
      final summary = currentSummary ??
          await ref.read(patientControllerProvider).getClinicalSummary(
                patientId: widget.patientId,
                asOfDate: _asOfDate,
              );
      if (!mounted) return;
      final changed = await showClinicalMetricHistoryDialog(
        context,
        ref: ref,
        patientId: widget.patientId,
        summary: summary,
        initialMetric: initialMetric,
      );
      if (changed && mounted) {
        ref.invalidate(patientClinicalSummaryProvider);
        ref.invalidate(doctorPatientsProvider);
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(
          context,
          e,
          'No se pudo cargar la evolución clínica.',
        );
      }
    }
  }

  Map<String, List<SessionDto>> _groupByDay(List<SessionDto> sessions) {
    final grouped = <String, List<SessionDto>>{};
    for (final session in sessions) {
      final key = session.effectiveDate ?? 'Sin fecha';
      grouped.putIfAbsent(key, () => []).add(session);
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {
      for (final key in sortedKeys)
        key: (grouped[key]!
          ..sort((a, b) {
            final bagComp = (a.bag ?? 999).compareTo(b.bag ?? 999);
            if (bagComp != 0) return bagComp;
            final aNight = a.isNightShift ? 1 : 0;
            final bNight = b.isNightShift ? 1 : 0;
            if (aNight != bNight) return aNight.compareTo(bNight);
            return (a.hour ?? '').compareTo(b.hour ?? '');
          })),
    };
  }

  String _monthLabel() {
    final value = _monthFormat.format(_selectedMonth);
    return value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);
  }

  String _formatDayTitle(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    final text = _dayFormat.format(parsed);
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  int _dayTotal(List<SessionDto> sessions) {
    return sessions.fold<int>(0, (t, s) => t + (s.partial ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final patientsAsync = ref.watch(doctorPatientsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del paciente')),
      body: patientsAsync.when(
        loading: () => const AppSkeletonScreen(itemCount: 4),
        error: (e, _) => AppErrorCard(
          message: 'Error al cargar pacientes',
          details: e.toString(),
          onRetry: () => ref.invalidate(doctorPatientsProvider),
        ),
        data: (patients) {
          final patient = patients.where((p) => p.id == widget.patientId).firstOrNull;

          if (patient == null) {
            return SafeArea(
              child: Center(
                child: AppEmptyState(
                  icon: PhosphorIconsRegular.userMinus,
                  message: 'El paciente solicitado no existe o no tienes acceso a él.',
                  actionLabel: 'Volver a mis pacientes',
                  onAction: () => context.go('/doctor/patients'),
                ),
              ),
            );
          }

          final clinicalSummaryAsync = ref.watch(
            patientClinicalSummaryProvider((
              patientId: widget.patientId,
              asOfDate: _asOfDate,
            )),
          );
          final sessionsAsync = ref.watch(
            monthSessionsProvider((
              patientId: widget.patientId,
              month: _selectedMonth,
            )),
          );
          final carryoverSessions = ref
              .watch(
                nextMonthCarryoverSessionsProvider((
                  patientId: widget.patientId,
                  month: _selectedMonth,
                )),
              )
              .valueOrNull ??
              const <SessionDto>[];
          final boundarySessions = ref
              .watch(
                auditBoundarySessionsProvider((
                  patientId: widget.patientId,
                  month: _selectedMonth,
                )),
              )
              .valueOrNull ??
              const <SessionDto>[];

          return SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 900;
                final headerBanner = ClinicalBaselineHeaderBanner(
                  patient: patient,
                  summaryAsync: clinicalSummaryAsync,
                  selectedMonth: _selectedMonth,
                  onEditBaseline: () => _openClinicalEditor(
                    patient,
                    clinicalSummaryAsync.valueOrNull,
                  ),
                  onViewEvolution: () => _openMetricEvolution(
                    patient,
                    clinicalSummaryAsync.valueOrNull,
                    ClinicalMetricType.dryWeight,
                  ),
                  onMetricTap: (metric) {
                    if (clinicalSummaryAsync.valueOrNull == null) {
                      _openClinicalEditor(patient, null);
                      return;
                    }
                    _openMetricEvolution(
                      patient,
                      clinicalSummaryAsync.valueOrNull,
                      metric,
                    );
                  },
                );

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1400),
                    child: Column(
                      children: [
                        if (isWide)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.md,
                              AppSpacing.lg,
                              AppSpacing.sm,
                            ),
                            child: headerBanner,
                          ),
                        Expanded(
                          child: sessionsAsync.when(
                            loading: () => isWide
                                ? const AppSkeletonScreen(itemCount: 4)
                                : ListView(
                                    padding: const EdgeInsets.all(AppSpacing.lg),
                                    children: [
                                      headerBanner,
                                      const SizedBox(height: AppSpacing.md),
                                      const SizedBox(
                                        height: 360,
                                        child: AppSkeletonScreen(itemCount: 3),
                                      ),
                                    ],
                                  ),
                            error: (e, _) {
                              final isAppEx =
                                  e.runtimeType.toString() == 'AppException';
                              return AppErrorCard(
                                message: 'Error al cargar los registros',
                                details: isAppEx
                                    ? (e as dynamic).message
                                    : 'No se pudieron cargar los registros de diálisis. $e',
                                onRetry: () => ref.invalidate(
                                  monthSessionsProvider,
                                ),
                              );
                            },
                            data: (sessions) {
                              final summary =
                                  MonthlyUltrafiltrationCalculator.calculate(
                                    month: _selectedMonth,
                                    sessions: sessions,
                                  );
                              final clinicalSummary =
                                  clinicalSummaryAsync.valueOrNull;
                              final targetDailyUfMl = clinicalSummary
                                  ?.snapshot[ClinicalMetricType.targetDailyUf]
                                  ?.primaryValue
                                  ?.round();
                              final tricolorResult =
                                  TricolorDailyBalanceAnalyzer.analyze(
                                    month: _selectedMonth,
                                    sessions: sessions,
                                    targetDailyUfMl: targetDailyUfMl,
                                  );
                              final auditSummary =
                                  SessionAuditAnalyzer.analyze(
                                    month: _selectedMonth,
                                    monthSessions: sessions,
                                    boundarySessions: boundarySessions,
                                  );

                              if (!identical(_lastGroupedSource, sessions)) {
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (!mounted) return;
                                  if (!identical(_lastGroupedSource, sessions)) {
                                    setState(() => _groupByDayCached(sessions));
                                  }
                                });
                              }

                              final grouped = _isHistoryExpanded
                                  ? _groupByDayCached(sessions)
                                  : (identical(_lastGroupedSource, sessions)
                                        ? _cachedGrouped
                                        : const <String, List<SessionDto>>{});
                              final currentMonth = DateTime(
                                DateTime.now().year,
                                DateTime.now().month,
                              );
                              final canGoForward = !DateTime(
                                _selectedMonth.year,
                                _selectedMonth.month + 1,
                              ).isAfter(currentMonth);

                              final dayEntries = grouped.entries.toList();

                              int daysInMonth = DateUtils.getDaysInMonth(
                                _selectedMonth.year,
                                _selectedMonth.month,
                              );
                              final dailyTotals = List<double>.filled(
                                daysInMonth,
                                0,
                              );

                              for (final s in sessions) {
                                if (s.effectiveDate == null) continue;
                                final date = DateTime.tryParse(
                                  s.effectiveDate!,
                                );
                                if (date == null) continue;
                                if (date.year == _selectedMonth.year &&
                                    date.month == _selectedMonth.month) {
                                  final total =
                                      s.partial ??
                                      ((s.infusion ?? 0) - (s.drainage ?? 0));
                                  dailyTotals[date.day - 1] += total;
                                }
                              }

                              int daysWithData = 0;
                              double sumData = 0;
                              for (final val in dailyTotals) {
                                if (val != 0) {
                                  daysWithData++;
                                  sumData += val;
                                }
                              }
                              final mean = daysWithData > 0
                                  ? sumData / daysWithData
                                  : 0.0;

                              final obsSessions = sessions
                                  .where(
                                    (s) => (s.observations ?? '')
                                        .trim()
                                        .isNotEmpty,
                                  )
                                  .toList();
                              final obsCount = obsSessions.length;
                              int? topSeverity;
                              for (final s in obsSessions) {
                                final sev = s.severityLevel ?? 3;
                                if (topSeverity == null || sev < topSeverity) {
                                  topSeverity = sev;
                                }
                              }
                              final Color obsBadgeColor;
                              switch (topSeverity) {
                                case 1:
                                  obsBadgeColor = AppColors.error;
                                  break;
                                case 2:
                                  obsBadgeColor = AppColors.warning;
                                  break;
                                default:
                                  obsBadgeColor = AppColors.primary;
                                  break;
                              }

                              Widget buildChartCard(int startIndex) {
                                Widget ufChartWidget =
                                    _DailyUltrafiltrationChart(
                                      month: _selectedMonth,
                                      tricolorResult: tricolorResult,
                                      mean: mean,
                                      onDayTapped: (day) {
                                        final groupedNow = _groupByDayCached(
                                          sessions,
                                        );
                                        final matched = groupedNow.entries
                                            .where((e) {
                                              final dt = DateTime.tryParse(
                                                e.key,
                                              );
                                              return dt != null &&
                                                  dt.day == day;
                                            })
                                            .firstOrNull;
                                        if (matched != null) {
                                          _requestJumpToDay(matched.key);
                                        }
                                      },
                                    );

                                Widget pieChartWidget = _ConcentrationPieChart(
                                  month: _selectedMonth,
                                  sessions: sessions,
                                  carryoverSessions: carryoverSessions,
                                );

                                Widget chartWidget = _selectedChartIndex == 0
                                    ? ufChartWidget
                                    : pieChartWidget;

                                final tricolorTooltip = tricolorResult
                                            .yellowThresholdMl ==
                                        null
                                    ? 'Verde: balance ≤ 0 ml (UF). Rojo: balance > 0 ml (retención). Cuando hay meta UF o promedio negativo ≥ 200 ml/día, el amarillo alerta UF baja (< 50% de la referencia).'
                                    : 'Verde: UF ≥ ${tricolorResult.yellowThresholdMl!.abs().round()} ml. Amarillo: balance ≤ 0 ml pero UF inferior al 50% de la referencia óptima (${tricolorResult.optimalReferenceMl!.abs().round()} ml). Rojo: retención (> 0 ml).';

                                return Card(
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.cardRadius,
                                    ),
                                    side: BorderSide(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .outlineVariant
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.lg,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _selectedChartIndex == 0
                                                    ? 'Balance Total Diario'
                                                    : 'Carga de Glucosa',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                                maxLines: 2,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            SegmentedButton<int>(
                                              segments: const [
                                                ButtonSegment(
                                                  value: 0,
                                                  icon: Icon(
                                                    PhosphorIconsRegular
                                                        .chartLineUp,
                                                    size: 16,
                                                  ),
                                                  label: Text('UF'),
                                                ),
                                                ButtonSegment(
                                                  value: 1,
                                                  icon: Icon(
                                                    PhosphorIconsRegular
                                                        .chartPieSlice,
                                                    size: 16,
                                                  ),
                                                  label: Text('Glucosa'),
                                                ),
                                              ],
                                              selected: {_selectedChartIndex},
                                              onSelectionChanged: (newSelection) {
                                                setState(() {
                                                  _selectedChartIndex =
                                                      newSelection.first;
                                                });
                                              },
                                              showSelectedIcon: false,
                                              style: const ButtonStyle(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                padding: WidgetStatePropertyAll(
                                                  EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _selectedChartIndex == 0
                                              ? 'Suma neta de extracciones y retenciones por jornada'
                                              : 'Eficacia osmótica promedio por concentración',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                        if (_selectedChartIndex == 0) ...[
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              _TricolorLegendChip(
                                                color: const Color(0xFF4CAF50),
                                                label:
                                                    'Óptimo ${tricolorResult.optimalPct.round()}%',
                                              ),
                                              _TricolorLegendChip(
                                                color: const Color(0xFFF59E0B),
                                                label:
                                                    'UF baja ${tricolorResult.warningPct.round()}%',
                                              ),
                                              _TricolorLegendChip(
                                                color: AppColors.error,
                                                label:
                                                    'Retención ${tricolorResult.retentionPct.round()}%',
                                              ),
                                              Tooltip(
                                                message: tricolorTooltip,
                                                triggerMode:
                                                    TooltipTriggerMode.tap,
                                                child: Icon(
                                                  PhosphorIconsRegular.info,
                                                  size: 16,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.touch_app_outlined,
                                                size: 16,
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Tocá una barra para desplegar e ir al detalle del día',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: AppSpacing.lg),
                                        chartWidget,
                                      ],
                                    ),
                                  ),
                                );
                              }

                              int sessionStartIndex = 0;
                              final items = <Widget>[];

                              if (!isWide) {
                                items.add(headerBanner);
                                items.add(const SizedBox(height: AppSpacing.md));
                              }

                              items.add(
                                _PatientMonthPanel(
                                  patient: patient,
                                  patientName:
                                      '${patient.name ?? "-"} ${patient.surname ?? ""}'
                                          .trim(),
                                  summary: summary,
                                  monthLabel: _monthLabel(),
                                  auditSummary: auditSummary,
                                  onOpenAuditModal: () {
                                    showTemporalAuditModal(
                                      context,
                                      summary: auditSummary,
                                      onDayChipTapped: _requestJumpToDay,
                                    );
                                  },
                                ),
                              );

                              items.add(
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.md,
                                    bottom: AppSpacing.md,
                                  ),
                                  child: _MonthFilterRow(
                                    monthLabel: _monthLabel(),
                                    onPickMonth: _pickMonth,
                                  ),
                                ),
                              );

                              if (!isWide) {
                                items.add(buildChartCard(items.length + 3));
                                items.add(const SizedBox(height: AppSpacing.md));
                              }

                              items.add(
                                Card(
                                  elevation: 0,
                                  margin: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: _isHistoryExpanded
                                        ? const BorderRadius.vertical(
                                            top: Radius.circular(
                                              AppSpacing.cardRadius,
                                            ),
                                          )
                                        : BorderRadius.circular(
                                            AppSpacing.cardRadius,
                                          ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.lg,
                                      AppSpacing.md,
                                      AppSpacing.lg,
                                      AppSpacing.md,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                onTap: () => setState(() {
                                                  _isHistoryExpanded =
                                                      !_isHistoryExpanded;
                                                }),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 4,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          'Historial de cambios',
                                                          style: Theme.of(context)
                                                              .textTheme
                                                              .titleMedium
                                                              ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      if (dayEntries.isNotEmpty)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 2,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: AppColors
                                                                .surfaceContainer,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  999,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            '${dayEntries.length} días',
                                                            style: const TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: AppColors
                                                                  .onSurfaceVariant,
                                                            ),
                                                          ),
                                                        ),
                                                      const SizedBox(width: 4),
                                                      Icon(
                                                        _isHistoryExpanded
                                                            ? Icons.expand_less
                                                            : Icons.expand_more,
                                                        size: 20,
                                                        color: AppColors
                                                            .onSurfaceVariant,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Mes anterior',
                                              onPressed: () => _changeMonth(-1),
                                              icon: const Icon(
                                                Icons.chevron_left,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Mes siguiente',
                                              onPressed: canGoForward
                                                  ? () => _changeMonth(1)
                                                  : null,
                                              icon: const Icon(
                                                Icons.chevron_right,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: obsCount > 0
                                                  ? 'Ver Observaciones ($obsCount en el mes)'
                                                  : 'Ver Observaciones',
                                              onPressed: () {
                                                showObservationsPanel(
                                                  context,
                                                  sessions,
                                                );
                                              },
                                              icon: Badge(
                                                isLabelVisible: obsCount > 0,
                                                label: Text('$obsCount!'),
                                                backgroundColor: obsBadgeColor,
                                                textColor: Colors.white,
                                                child: const Icon(
                                                  PhosphorIconsRegular
                                                      .stethoscope,
                                                ),
                                              ),
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                            if (_generatingPdf)
                                              const Padding(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                ),
                                                child: SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                ),
                                              )
                                            else
                                              PopupMenuButton<int>(
                                                icon: const Icon(
                                                  Icons.picture_as_pdf_outlined,
                                                ),
                                                tooltip: 'Generar reporte PDF',
                                                onSelected: (value) {
                                                  if (value == 0) {
                                                    _generatePdf(
                                                      patient,
                                                      sessions,
                                                    );
                                                  } else if (value == 1) {
                                                    _generateCustomRangePdf(
                                                      patient,
                                                    );
                                                  }
                                                },
                                                itemBuilder: (context) => const [
                                                  PopupMenuItem(
                                                    value: 0,
                                                    child: Text(
                                                      'Reporte de este mes',
                                                    ),
                                                  ),
                                                  PopupMenuItem(
                                                    value: 1,
                                                    child: Text(
                                                      'Reporte por Rango Personalizado',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                        if (!_isHistoryExpanded) ...[
                                          const SizedBox(height: 6),
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            onTap: () => setState(() {
                                              _isHistoryExpanded = true;
                                            }),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 4,
                                                  ),
                                              child: Text(
                                                sessions.isEmpty
                                                    ? 'Sin registros en ${_monthLabel()}.'
                                                    : 'Historial colapsado (${sessions.length} cambios). Tocá para desplegar o seleccioná una barra en el gráfico.',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: AppColors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );

                              sessionStartIndex = items.length;

                              if (_isHistoryExpanded) {
                                items.add(
                                  Container(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surface,
                                    height: 1,
                                  ),
                                );
                                sessionStartIndex = items.length;

                                if (sessions.isEmpty) {
                                  items.add(
                                    const Card(
                                      elevation: 0,
                                      margin: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          bottom: Radius.circular(
                                            AppSpacing.cardRadius,
                                          ),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: EdgeInsets.all(AppSpacing.lg),
                                        child: AppEmptyState(
                                          message:
                                              'No hay cambios para este mes.',
                                          icon: Icons.calendar_today,
                                        ),
                                      ),
                                    ),
                                  );
                                } else {
                                  for (int i = 0; i < dayEntries.length; i++) {
                                    final isLast = i == dayEntries.length - 1;
                                    final entry = dayEntries[i];
                                    final daySessions = entry.value;

                                    items.add(
                                      Card(
                                        elevation: 0,
                                        margin: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: isLast
                                              ? const BorderRadius.vertical(
                                                  bottom: Radius.circular(
                                                    AppSpacing.cardRadius,
                                                  ),
                                                )
                                              : BorderRadius.zero,
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            AppSpacing.lg,
                                            0,
                                            AppSpacing.lg,
                                            isLast
                                                ? AppSpacing.lg
                                                : AppSpacing.sm,
                                          ),
                                          child: Card(
                                            elevation: 0,
                                            margin: EdgeInsets.zero,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppSpacing.cardRadius,
                                                  ),
                                              side: BorderSide(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.outlineVariant,
                                              ),
                                            ),
                                            child: ExpansionTile(
                                              controller: _tileControllers
                                                  .putIfAbsent(
                                                    i,
                                                    () =>
                                                        ExpansibleController(),
                                                  ),
                                              initiallyExpanded: false,
                                              title: DaySessionGroupTitle(
                                                dayTitle: _formatDayTitle(
                                                  entry.key,
                                                ),
                                                changesCount:
                                                    daySessions.length,
                                                totalMl: _dayTotal(daySessions),
                                                hasObservations: daySessions
                                                    .any(
                                                      (s) =>
                                                          (s.observations ?? '')
                                                              .trim()
                                                              .isNotEmpty,
                                                    ),
                                                hasAuditAlert: auditSummary
                                                    .daysWithAuditAlert
                                                    .contains(entry.key),
                                              ),
                                              children: daySessions
                                                  .map(
                                                    (s) => SessionExpansionCard(
                                                      session: s,
                                                      showAuditInfo: true,
                                                      auditResult: auditSummary
                                                          .bySessionId[s.id],
                                                    ),
                                                  )
                                                  .toList(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                }

                                _schedulePendingDayScroll(
                                  dayEntries: dayEntries,
                                  sessionStartIndex: sessionStartIndex,
                                  totalItemsCount: items.length,
                                );
                              }

                              final listWidget = RefreshIndicator(
                                onRefresh: () async {
                                  final monthParams = (
                                    patientId: widget.patientId,
                                    month: _selectedMonth,
                                  );
                                  ref.invalidate(
                                    nextMonthCarryoverSessionsProvider(
                                      monthParams,
                                    ),
                                  );
                                  ref.invalidate(
                                    auditBoundarySessionsProvider(monthParams),
                                  );
                                  ref.invalidate(
                                    monthSessionsProvider(monthParams),
                                  );
                                  await ref.read(
                                    monthSessionsProvider(monthParams).future,
                                  );
                                },
                                child: ScrollablePositionedList.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  itemScrollController: _itemScrollController,
                                  padding: EdgeInsets.all(
                                    isWide ? 0 : AppSpacing.lg,
                                  ),
                                  itemCount: items.length,
                                  itemBuilder: (context, index) => items[index],
                                ),
                              );

                              if (isWide) {
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.lg,
                                    0,
                                    AppSpacing.lg,
                                    AppSpacing.lg,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 4, child: listWidget),
                                      const SizedBox(width: AppSpacing.lg),
                                      Expanded(
                                        flex: 6,
                                        child: SingleChildScrollView(
                                          child: buildChartCard(
                                            sessionStartIndex,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              return listWidget;
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _TricolorLegendChip extends StatelessWidget {
  final Color color;
  final String label;

  const _TricolorLegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientMonthPanel extends StatelessWidget {
  final MeResponse patient;
  final String patientName;
  final String monthLabel;
  final MonthlyUltrafiltrationSummary summary;
  final AuditMonthlySummary auditSummary;
  final VoidCallback onOpenAuditModal;

  const _PatientMonthPanel({
    required this.patient,
    required this.patientName,
    required this.monthLabel,
    required this.summary,
    required this.auditSummary,
    required this.onOpenAuditModal,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weeklyItems = summary.weeklyItems;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Resumen clínico · $monthLabel',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            PhosphorIconsRegular.heartbeat,
                            color: scheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cambios diarios',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatAvg(summary.totalChanges, summary.elapsedDays),
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final mItem = summary.monthlyItem;
                      final isRetention = mItem.status == WeeklyFluidStatus.retention;
                      final isUf = mItem.status == WeeklyFluidStatus.ultrafiltration;
                      final accentColor = isRetention
                          ? const Color(0xFFC0392B)
                          : isUf
                              ? const Color(0xFF2E7D32)
                              : scheme.onSurfaceVariant;
                      final bgColor = isRetention
                          ? const Color(0xFFC0392B).withValues(alpha: 0.08)
                          : isUf
                              ? const Color(0xFF2E7D32).withValues(alpha: 0.08)
                              : scheme.surfaceContainerHighest.withValues(alpha: 0.4);
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                PhosphorIconsRegular.drop,
                                color: accentColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isRetention ? 'Retención mensual' : 'UF mensual',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    mItem.formattedValue,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: accentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 650 ? 2 : 4;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisSpacing: AppSpacing.sm,
                    mainAxisExtent: 84,
                  ),
                  itemBuilder: (context, index) => _DoctorWeeklyUfTile(
                    item: weeklyItems[index],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _TemporalAuditSummaryBar(
              auditSummary: auditSummary,
              onOpenAuditModal: onOpenAuditModal,
            ),
          ],
        ),
      ),
    );
  }

  String _formatAvg(int total, int days) {
    if (days <= 0) return '0';
    final avg = total / days;
    if (avg == avg.truncateToDouble()) return avg.toInt().toString();
    return avg
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0*$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}

class _DoctorWeeklyUfTile extends StatelessWidget {
  final WeeklyFluidSummaryItem item;

  const _DoctorWeeklyUfTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Color badgeBg;
    Color badgeTextColor;
    Color valueColor;

    switch (item.status) {
      case WeeklyFluidStatus.ultrafiltration:
        badgeBg = const Color(0xFFE8F5E9); // Verde menta pastel suave
        badgeTextColor = const Color(0xFF2E7D32); // Verde clínico oscuro
        valueColor = const Color(0xFF1B5E20);
        break;
      case WeeklyFluidStatus.retention:
        badgeBg = const Color(0xFFFBE9E7); // Terracota / melocotón suave anti-pánico
        badgeTextColor = const Color(0xFFC0392B); // Terracota suave
        valueColor = const Color(0xFFC0392B);
        break;
      case WeeklyFluidStatus.neutral:
        badgeBg = scheme.surfaceContainerHighest;
        badgeTextColor = scheme.onSurface;
        valueColor = scheme.primary;
        break;
      case WeeklyFluidStatus.noData:
        badgeBg = scheme.surfaceContainerHighest.withValues(alpha: 0.5);
        badgeTextColor = scheme.onSurfaceVariant;
        valueColor = scheme.onSurfaceVariant.withValues(alpha: 0.7);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Semana ${item.weekNumber}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: item.tooltipMessage,
                triggerMode: TooltipTriggerMode.tap,
                preferBelow: false,
                showDuration: const Duration(seconds: 10),
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C3E50),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: badgeTextColor.withValues(alpha: 0.25),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.statusLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: badgeTextColor,
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted,
                            decorationColor: badgeTextColor.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          PhosphorIconsRegular.info,
                          size: 9.5,
                          color: badgeTextColor.withValues(alpha: 0.75),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            item.dateRangeLabel,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              item.formattedValue,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthFilterRow extends StatelessWidget {
  final String monthLabel;
  final VoidCallback onPickMonth;

  const _MonthFilterRow({required this.monthLabel, required this.onPickMonth});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Filtrar mes',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        InkWell(
          onTap: onPickMonth,
          borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  monthLabel,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  PhosphorIconsRegular.calendarBlank,
                  color: scheme.primary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChartData {
  final String day;
  final double value;
  final Color color;
  _ChartData(this.day, this.value, this.color);
}

class _TemporalAuditSummaryBar extends StatelessWidget {
  final AuditMonthlySummary auditSummary;
  final VoidCallback onOpenAuditModal;

  const _TemporalAuditSummaryBar({
    required this.auditSummary,
    required this.onOpenAuditModal,
  });

  @override
  Widget build(BuildContext context) {
    if (auditSummary.trackedSessions == 0) {
      return InkWell(
        onTap: onOpenAuditModal,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: const Row(
            children: [
              Icon(
                PhosphorIconsRegular.clock,
                size: 16,
                color: AppColors.onSurfaceVariant,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Registros previos sin marca temporal de auditoría',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                'Detalle',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final pct = (auditSummary.timelyWithin24hRate * 100).round();
    final hasAlert = auditSummary.hasRelevantDeviations;
    final accent = hasAlert ? AppColors.warning : AppColors.success;
    final bg = hasAlert
        ? AppColors.warningContainer.withValues(alpha: 0.25)
        : AppColors.successContainer.withValues(alpha: 0.4);

    final parts = <String>['$pct% cargados dentro de 24h'];
    if (auditSummary.burstEvents.isNotEmpty) {
      parts.add('${auditSummary.burstEvents.length} ráfaga(s) en bloque');
    } else if (auditSummary.asyncDelayedCount > 0 ||
        auditSummary.futureDeclaredCount > 0) {
      final deviations =
          auditSummary.asyncDelayedCount + auditSummary.futureDeclaredCount;
      parts.add('$deviations registro(s) con desvío');
    }

    return InkWell(
      onTap: onOpenAuditModal,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(
              hasAlert
                  ? PhosphorIconsRegular.warningCircle
                  : PhosphorIconsRegular.checkCircle,
              size: 16,
              color: accent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                parts.join(' · '),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
            ),
            Text(
              'Ver auditoría',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: hasAlert ? AppColors.warning : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyUltrafiltrationChart extends StatefulWidget {
  final DateTime month;
  final TricolorMonthlyResult tricolorResult;
  final double mean;
  final void Function(int day)? onDayTapped;

  const _DailyUltrafiltrationChart({
    required this.month,
    required this.tricolorResult,
    required this.mean,
    this.onDayTapped,
  });

  @override
  State<_DailyUltrafiltrationChart> createState() =>
      _DailyUltrafiltrationChartState();
}

class _DailyUltrafiltrationChartState
    extends State<_DailyUltrafiltrationChart> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final List<_ChartData> chartData = [];

    double minVal = -1200;
    double maxVal = 400;

    int daysWithData = 0;

    final List<_ChartData> meanChartData = [];

    for (final entry in widget.tricolorResult.days) {
      final val = entry.balanceMl;
      final Color barColor;
      switch (entry.zone) {
        case DailyBalanceZone.retention:
          barColor = scheme.error;
          break;
        case DailyBalanceZone.lowUfWarning:
          barColor = const Color(0xFFF59E0B);
          break;
        case DailyBalanceZone.optimalUf:
        case DailyBalanceZone.noData:
          barColor = const Color(0xFF4CAF50);
          break;
      }

      chartData.add(
        _ChartData(entry.day.toString(), val, barColor),
      );

      meanChartData.add(
        _ChartData(entry.day.toString(), widget.mean, scheme.primary),
      );

      if (entry.zone != DailyBalanceZone.noData) {
        daysWithData++;
      }
      if (val < minVal) minVal = val;
      if (val > maxVal) maxVal = val;
    }
    
    if (minVal < -1200) minVal -= 100;
    if (maxVal > 400) maxVal += 100;
    
    return SizedBox(
      height: 250,
      width: double.infinity,
      child: SfCartesianChart(
        plotAreaBorderWidth: 0,
        margin: const EdgeInsets.only(top: 10, right: 10, bottom: 5),
        trackballBehavior: TrackballBehavior(
          enable: true,
          activationMode: ActivationMode.singleTap,
          lineType: TrackballLineType.vertical,
          lineColor: scheme.primary.withValues(alpha: 0.5),
          lineWidth: 1.5,
          lineDashArray: const <double>[5, 5],
          tooltipDisplayMode: TrackballDisplayMode.floatAllPoints,
          builder: (BuildContext context, TrackballDetails trackballDetails) {
            final point = trackballDetails.point;
            final isMedia = trackballDetails.seriesIndex == 1 ||
                (trackballDetails.series != null && trackballDetails.series.name == 'Media Mensual');
            final yVal = point?.y;
            String valStr = '';
            if (yVal is num) {
              valStr = yVal % 1 == 0 ? '${yVal.toInt()} ml' : '${yVal.toStringAsFixed(1)} ml';
            } else {
              valStr = '$yVal ml';
            }
            final text = isMedia ? 'Media: $valStr' : 'Día ${point?.x}: $valStr';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                text,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          },
        ),
        primaryXAxis: CategoryAxis(
          placeLabelsNearAxisLine: false,
          majorGridLines: const MajorGridLines(width: 0),
          axisLine: const AxisLine(width: 0),
          labelStyle: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
          interval: chartData.length > 15 ? 5 : 2,
          labelIntersectAction: AxisLabelIntersectAction.hide,
        ),
        primaryYAxis: NumericAxis(
          minimum: minVal,
          maximum: maxVal,
          axisLine: const AxisLine(width: 0),
          majorTickLines: const MajorTickLines(size: 0),
          majorGridLines: MajorGridLines(
            width: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            dashArray: const <double>[5, 5],
          ),
          plotBands: <PlotBand>[
            PlotBand(
              isVisible: true,
              start: 0,
              end: 0,
              color: Colors.transparent,
              borderWidth: 1.8,
              borderColor: scheme.onSurfaceVariant.withValues(alpha: 0.65),
              shouldRenderAboveSeries: true,
            ),
          ],
          labelStyle: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
        ),
        legend: Legend(
          isVisible: true,
          position: LegendPosition.bottom,
          toggleSeriesVisibility: true,
          textStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600),
          iconHeight: 12,
          iconWidth: 12,
        ),
        series: <CartesianSeries<_ChartData, String>>[
          ColumnSeries<_ChartData, String>(
            name: 'Total del día',
            dataSource: chartData,
            xValueMapper: (_ChartData data, _) => data.day,
            yValueMapper: (_ChartData data, _) => data.value,
            pointColorMapper: (_ChartData data, _) => data.color,
            borderRadius: BorderRadius.circular(2),
            animationDuration: 1000,
            onPointTap: (ChartPointDetails details) {
              if (widget.onDayTapped != null && details.pointIndex != null) {
                final day = int.tryParse(chartData[details.pointIndex!].day);
                if (day != null) widget.onDayTapped!(day);
              }
            },
          ),
          if (daysWithData > 0)
            LineSeries<_ChartData, String>(
              name: 'Media Mensual',
              initialIsVisible: true,
              dataSource: meanChartData,
              xValueMapper: (_ChartData data, _) => data.day,
              yValueMapper: (_ChartData data, _) => data.value,
              color: scheme.primary,
              width: 2,
              dashArray: const <double>[5, 5],
              enableTooltip: false,
              markerSettings: const MarkerSettings(isVisible: false),
              animationDuration: 1000,
            ),
        ],
      ),
    );
  }
}

class _MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const _MonthYearPickerDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int selectedYear;
  late int selectedMonth;
  static const monthNames = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  @override
  void initState() {
    super.initState();
    selectedYear = widget.initialDate.year;
    selectedMonth = widget.initialDate.month;
  }

  bool _isMonthEnabled(int month) {
    final candidate = DateTime(selectedYear, month);
    final min = DateTime(widget.firstDate.year, widget.firstDate.month);
    final max = DateTime(widget.lastDate.year, widget.lastDate.month);
    return !candidate.isBefore(min) && !candidate.isAfter(max);
  }

  @override
  Widget build(BuildContext context) {
    final years = List.generate(
      widget.lastDate.year - widget.firstDate.year + 1,
      (index) => widget.firstDate.year + index,
    ).reversed.toList();

    return AlertDialog(
      title: const Text('Seleccionar mes'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: selectedYear,
              decoration: const InputDecoration(labelText: 'Año'),
              items: years
                  .map(
                    (y) =>
                        DropdownMenuItem(value: y, child: Text(y.toString())),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  selectedYear = value;
                  if (!_isMonthEnabled(selectedMonth)) {
                    selectedMonth = List.generate(
                      12,
                      (i) => i + 1,
                    ).where(_isMonthEnabled).first;
                  }
                });
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: List.generate(12, (index) {
                final month = index + 1;
                final isSelected = selectedMonth == month;
                return ChoiceChip(
                  label: Text(
                    monthNames[index],
                    style: TextStyle(
                      color: isSelected
                          ? Theme.of(context).colorScheme.onPrimary
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  selectedColor: Theme.of(context).colorScheme.primary,
                  selected: isSelected,
                  onSelected: _isMonthEnabled(month)
                      ? (_) => setState(() => selectedMonth = month)
                      : null,
                );
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, DateTime(selectedYear, selectedMonth)),
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}

class _PieChartData {
  final String label;
  final int count;
  final int pairedCount;
  final Color color;
  final String percentageText;
  final int? avgYieldMl;

  _PieChartData(
    this.label,
    this.count,
    this.pairedCount,
    this.color,
    this.percentageText,
    this.avgYieldMl,
  );
}

class _ConcentrationPieChart extends StatelessWidget {
  final DateTime month;
  final List<SessionDto> sessions;
  final List<SessionDto> carryoverSessions;

  const _ConcentrationPieChart({
    required this.month,
    required this.sessions,
    this.carryoverSessions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final summary = GlucoseLoadCalculator.calculate(
      month: month,
      sessions: sessions,
      carryoverSessions: carryoverSessions,
    );

    final scheme = Theme.of(context).colorScheme;
    final int totalBags = summary.totalBags;

    final List<_PieChartData> dataSource = [];
    int fallbackColorIndex = 0;
    final fallbackColors = [
      const Color(0xFF2196F3), // Azul
      const Color(0xFFFF9800), // Naranja
      const Color(0xFF00BCD4), // Cyan
      const Color(0xFFE91E63), // Rosa
      const Color(0xFF3F51B5), // Indigo
      const Color(0xFF795548), // Marrón
    ];

    for (final item in summary.items) {
      final label = '${formatConcentrationValue(item.concentration)}%';

      Color color;
      final semantic = BagBrandCatalog.semanticColorForConcentration(
        item.concentration,
      );
      if (semantic != null) {
        color = semantic;
      } else {
        color = fallbackColors[fallbackColorIndex % fallbackColors.length];
        fallbackColorIndex++;
      }

      final percentage = totalBags > 0
          ? (item.bagCount / totalBags * 100).toStringAsFixed(1).replaceAll('.', ',')
          : '0,0';

      dataSource.add(
        _PieChartData(
          label,
          item.bagCount,
          item.pairedCount,
          color,
          '$percentage%',
          item.avgYieldMl,
        ),
      );
    }

    if (dataSource.isEmpty) {
      return SizedBox(
        height: 250,
        child: Center(
          child: Text(
            'No hay datos de concentración en este mes',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 220,
          width: double.infinity,
          child: SfCircularChart(
            margin: EdgeInsets.zero,
            legend: const Legend(isVisible: false),
            annotations: <CircularChartAnnotation>[
              CircularChartAnnotation(
                widget: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$totalBags',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      'Cambios',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            tooltipBehavior: TooltipBehavior(
              enable: true,
              builder: (dynamic data, dynamic point, dynamic series, int pointIndex, int seriesIndex) {
                final pieData = data as _PieChartData;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    '${pieData.percentageText} del total',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              },
            ),
            series: <CircularSeries>[
              DoughnutSeries<_PieChartData, String>(
                dataSource: dataSource,
                xValueMapper: (_PieChartData data, _) => data.label,
                yValueMapper: (_PieChartData data, _) => data.count,
                pointColorMapper: (_PieChartData data, _) => data.color,
                dataLabelMapper: (_PieChartData data, _) => data.label,
                dataLabelSettings: DataLabelSettings(
                  isVisible: true,
                  textStyle: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                  labelPosition: ChartDataLabelPosition.outside,
                  labelIntersectAction: LabelIntersectAction.shift,
                  connectorLineSettings: const ConnectorLineSettings(
                    type: ConnectorType.curve,
                    length: '10%',
                  ),
                ),
                innerRadius: '60%',
                radius: '70%',
                animationDuration: 800,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: dataSource.map((data) {
            final avgYield = data.avgYieldMl;
            final formattedAvg = avgYield == null
                ? '-- ml/cambio'
                : '${avgYield > 0 ? '+' : ''}$avgYield ml/cambio';
            final tooltipMessage = avgYield == null
                ? 'Aún no hay un drenaje posterior registrado (≤24h) para los ${data.count} cambios al ${data.label} del mes'
                : (data.pairedCount == data.count
                      ? 'Promedio Infusión(i) - Drenaje(i+1) en los ${data.count} cambios al ${data.label} del mes'
                      : 'Promedio Infusión(i) - Drenaje(i+1) en ${data.pairedCount} de ${data.count} cambios al ${data.label} con drenaje posterior (≤24h)');
            final yieldColor = avgYield == null
                ? scheme.onSurfaceVariant
                : (avgYield <= 0 ? scheme.primary : scheme.error);
            return Tooltip(
              message: tooltipMessage,
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(minutes: 5),
              enableTapToDismiss: true,
              preferBelow: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: TextStyle(
                color: scheme.onInverseSurface,
                fontSize: 12,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: data.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${data.label} (${data.count} cambios)',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                        Text(
                          'Rendimiento: $formattedAvg',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: yieldColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      PhosphorIconsRegular.info,
                      size: 14,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}





