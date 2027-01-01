import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/providers/providers.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/core/widgets/widgets.dart';
import 'package:frontend_dialysis_record/features/auth/providers/auth_providers.dart';
import 'package:frontend_dialysis_record/features/patients/views/widgets/session_expansion_card.dart';
import 'package:frontend_dialysis_record/features/reports/custom_range_dialysis_pdf_service.dart';
import 'package:frontend_dialysis_record/features/reports/monthly_dialysis_pdf_service.dart';
import 'package:frontend_dialysis_record/features/reports/pdf_export_service.dart';
import 'package:frontend_dialysis_record/features/reports/widgets/report_date_range_sheet.dart';
import 'package:frontend_dialysis_record/features/sessions/models/custom_range_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_summary.dart';
import 'package:frontend_dialysis_record/features/sessions/views/session_create_bottom_sheet.dart';
import 'package:frontend_dialysis_record/features/sessions/views/widgets/day_session_group_title.dart';

class PatientHistoryScreen extends ConsumerStatefulWidget {
  const PatientHistoryScreen({super.key});

  @override
  ConsumerState<PatientHistoryScreen> createState() =>
      _PatientHistoryScreenState();
}

class _PatientHistoryScreenState extends ConsumerState<PatientHistoryScreen> {
  late DateTime _selectedMonth;
  late Future<List<SessionDto>> _sessionsFuture;

  final DateFormat _monthFormat = DateFormat('MMMM yyyy', 'es');
  final DateFormat _dayLabelFormat = DateFormat('EEEE dd/MM', 'es');
  final MonthlyDialysisPdfService _pdfService = MonthlyDialysisPdfService();
  final CustomRangeDialysisPdfService _customRangePdfService =
      CustomRangeDialysisPdfService();
  bool _generatingPdf = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
    _reloadFutures();
  }

  void _reloadFutures() {
    _sessionsFuture = _loadMonth();
  }

  Future<List<SessionDto>> _loadMonth() {
    final me = ref.read(authStateProvider).valueOrNull;
    final patientId = me?.id;
    if (patientId == null) return Future.value([]);

    final patientCtrl = ref.read(patientControllerProvider);
    return patientCtrl.getSessionsByDateRange(
      patientId: patientId,
      startDate: DateTime(_selectedMonth.year, _selectedMonth.month, 1),
      endDate: DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0),
    );
  }

  void _reload() => setState(_reloadFutures);

  void _changeMonth(int increment) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + increment,
      );
      _reloadFutures();
    });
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

    if (picked == null) return;

    setState(() {
      _selectedMonth = DateTime(picked.year, picked.month);
      _reloadFutures();
    });
  }

  Future<void> _generatePdf() async {
    setState(() => _generatingPdf = true);
    try {
      final me = ref.read(authStateProvider).valueOrNull;
      final sessions = await _loadMonth();
      final summary = MonthlyUltrafiltrationCalculator.calculate(
        month: _selectedMonth,
        sessions: sessions,
      );
      final bytes = await _pdfService.buildMonthlyReport(
        patient: me!,
        month: _selectedMonth,
        sessions: sessions,
        summary: summary,
      );
      final fileName =
          'reporte_${_selectedMonth.month.toString().padLeft(2, '0')}_${_selectedMonth.year}.pdf';
          
      if (mounted) {
        PdfExportService.viewOrDownloadPdf(
          context: context,
          pdfBytes: bytes,
          filename: fileName,
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(context, e, 'No se pudo generar el PDF.');
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  Future<void> _generateCustomRangePdf() async {
    final range = await showReportDateRangeSheet(context);
    if (range == null || !mounted) return;

    setState(() => _generatingPdf = true);
    try {
      final me = ref.read(authStateProvider).valueOrNull;
      final patientId = me?.id;
      if (patientId == null) return;

      final patientCtrl = ref.read(patientControllerProvider);
      final sessions = await patientCtrl.getSessionsByDateRange(
        patientId: patientId,
        startDate: range.start,
        endDate: range.end,
      );

      final summary = CustomRangeUltrafiltrationCalculator.calculate(
        startDate: range.start,
        endDate: range.end,
        sessions: sessions,
      );

      final bytes = await _customRangePdfService.buildCustomRangeReport(
        patient: me!,
        startDate: range.start,
        endDate: range.end,
        sessions: sessions,
        summary: summary,
      );

      final DateFormat dayMonth = DateFormat('dd_MM');
      final DateFormat dayMonthYear = DateFormat('dd_MM_yyyy');
      final fileName =
          'reporte_${dayMonth.format(range.start)}_${dayMonthYear.format(range.end)}.pdf';

      if (mounted) {
        PdfExportService.viewOrDownloadPdf(
          context: context,
          pdfBytes: bytes,
          filename: fileName,
        );
      }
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

  DateTime? _parseDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return null;
    final iso = DateTime.tryParse(dateStr);
    if (iso != null) return iso;
    final parts = dateStr.split(RegExp(r'[/.-]'));
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final y = int.tryParse(parts[2]);
      if (d != null && m != null && y != null) {
        if (y > 1000 && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          return DateTime(y, m, d);
        }
        if (d > 1000 && m >= 1 && m <= 12 && y >= 1 && y <= 31) {
          return DateTime(d, m, y);
        }
      }
    }
    return null;
  }

  Future<void> _editSession(SessionDto session) async {
    if (session.id == null) return;
    final me = ref.read(authStateProvider).valueOrNull;
    final initialDate = _parseDate(session.date) ?? DateTime.now();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SessionCreateBottomSheet(
        initialDate: initialDate,
        initialSession: session,
        customConcentrations: me?.customConcentrations ?? [],
        bagBrand: me?.bagBrand ?? BagBrand.nefra,
        onSubmit: (data) async {
          try {
            final patientCtrl = ref.read(patientControllerProvider);
            await patientCtrl.updateSession(
              sessionId: session.id!,
              date: data.date,
              hour: data.hour,
              bag: data.bag,
              concentration: data.concentration,
              infusion: data.infusion,
              drainage: data.drainage,
              observations: data.observations,
            );
            if (!mounted) return;
            AppSnackBar.success(context, 'Cambio actualizado');
            _reload();
          } catch (e) {
            if (mounted) {
              AppSnackBar.showException(
                context,
                e,
                'No se pudo actualizar el cambio.',
              );
            }
            rethrow;
          }
        },
      ),
    );
  }

  Future<void> _deleteSession(SessionDto session) async {
    if (session.id == null) return;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'Eliminar cambio',
      message: 'Esta acción eliminará el registro seleccionado.',
      confirmLabel: 'Eliminar',
    );
    if (!confirmed) return;

    try {
      final patientCtrl = ref.read(patientControllerProvider);
      await patientCtrl.deleteSession(sessionId: session.id!);
      if (!mounted) return;
      AppSnackBar.success(context, 'Cambio eliminado');
      _reload();
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(context, e, 'No se pudo eliminar el cambio.');
      }
    }
  }

  Map<String, List<SessionDto>> _groupByDay(List<SessionDto> sessions) {
    final grouped = <String, List<SessionDto>>{};
    for (final s in sessions) {
      final key = s.effectiveDate ?? 'Sin fecha';
      grouped.putIfAbsent(key, () => []).add(s);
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

  String _formatDayTitle(String isoDate) {
    try {
      final date = DateTime.parse(isoDate);
      return _capitalize(_dayLabelFormat.format(date));
    } catch (_) {
      return isoDate;
    }
  }

  int _dayTotal(List<SessionDto> sessions) {
    return sessions.fold<int>(0, (total, s) => total + (s.partial ?? 0));
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<SessionDto>>(
        future: _sessionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppSkeletonScreen(title: 'Historial', itemCount: 4);
          }

          if (snapshot.hasError) {
            return AppErrorCard(
              message: 'No se pudo cargar el historial.',
              details: snapshot.error.toString(),
              onRetry: _reload,
            );
          }

          final sessions = snapshot.data ?? [];
          final grouped = _groupByDay(sessions);
          final monthLabel = _capitalize(_monthFormat.format(_selectedMonth));
          final summary = MonthlyUltrafiltrationCalculator.calculate(
            month: _selectedMonth,
            sessions: sessions,
          );

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: RefreshIndicator(
                onRefresh: () async {
                  final future = _loadMonth();
                  setState(() {
                    _sessionsFuture = future;
                  });
                  await future;
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: 5 + (sessions.isEmpty ? 1 : grouped.length),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Historial',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                          Text(
                            'Tus registros de diálisis',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ).withEntryAnimation();
                  }
                  if (index == 1) {
                    return _UltrafiltrationSummaryCard(
                      summary: summary,
                    ).withEntryAnimation();
                  }
                  if (index == 2) {
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: _MonthFilterCard(
                        monthLabel: monthLabel,
                        onPickMonth: _pickMonth,
                      ),
                    );
                  }
                  if (index == 3) {
                    return const SizedBox(height: AppSpacing.lg);
                  }
                  if (index == 4) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Historial de cambios',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Mes anterior',
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () => _changeMonth(-1),
                          ),
                          IconButton(
                            tooltip: 'Mes siguiente',
                            icon: const Icon(Icons.chevron_right),
                            onPressed:
                                !DateTime(
                                  _selectedMonth.year,
                                  _selectedMonth.month + 1,
                                ).isAfter(
                                  DateTime(
                                    DateTime.now().year,
                                    DateTime.now().month,
                                  ),
                                )
                                ? () => _changeMonth(1)
                                : null,
                          ),
                          if (_generatingPdf)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else
                            PopupMenuButton<int>(
                              icon: const Icon(PhosphorIconsRegular.filePdf),
                              tooltip: 'Generar reporte PDF',
                              onSelected: (value) {
                                if (value == 0) {
                                  _generatePdf();
                                } else if (value == 1) {
                                  _generateCustomRangePdf();
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 0,
                                  child: Text('Reporte de este mes'),
                                ),
                                PopupMenuItem(
                                  value: 1,
                                  child: Text('Reporte por Rango Personalizado'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                  }

                  if (sessions.isEmpty) {
                    return const Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(AppSpacing.cardRadius),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: AppEmptyState(
                          message: 'No hay cambios registrados para este mes.',
                          icon: PhosphorIconsRegular.calendarX,
                        ),
                      ),
                    );
                  }

                  final isLast = index - 5 == grouped.length - 1;
                  final entry = grouped.entries.elementAt(index - 5);
                  final daySessions = entry.value;
                  final total = _dayTotal(daySessions);
                  final hasObservations = daySessions.any(
                    (s) => (s.observations ?? '').trim().isNotEmpty,
                  );

                  return Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: isLast
                          ? const BorderRadius.vertical(
                              bottom: Radius.circular(AppSpacing.cardRadius),
                            )
                          : BorderRadius.zero,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        isLast ? AppSpacing.lg : AppSpacing.sm,
                      ),
                      child:
                          Card(
                            elevation: 0,
                            margin: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.cardRadius,
                              ),
                              side: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            child: ExpansionTile(
                              initiallyExpanded: false,
                              tilePadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: AppSpacing.xs,
                              ),
                              title: DaySessionGroupTitle(
                                dayTitle: _formatDayTitle(entry.key),
                                changesCount: daySessions.length,
                                totalMl: total,
                                hasObservations: hasObservations,
                              ),
                              childrenPadding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                0,
                                AppSpacing.md,
                                AppSpacing.md,
                              ),
                              children: daySessions
                                  .map(
                                    (s) => SessionExpansionCard(
                                      session: s,
                                      onEdit: s.id == null
                                          ? null
                                          : () => _editSession(s),
                                      onDelete: s.id == null
                                          ? null
                                          : () => _deleteSession(s),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ).withEntryAnimation(
                            delay: Duration(milliseconds: 50 * (index - 5)),
                          ),
                    ),
                  );
                },
              ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MonthFilterCard extends StatelessWidget {
  final String monthLabel;
  final VoidCallback onPickMonth;

  const _MonthFilterCard({required this.monthLabel, required this.onPickMonth});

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

class _UltrafiltrationSummaryCard extends StatelessWidget {
  final MonthlyUltrafiltrationSummary summary;

  const _UltrafiltrationSummaryCard({required this.summary});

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
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  ),
                  child: Icon(
                    PhosphorIconsRegular.heartbeat,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Promedio de cambios diarios',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Balance mensual: ${summary.monthlyItem.formattedValue} (${summary.monthlyItem.statusLabel})',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: summary.monthlyItem.status == WeeklyFluidStatus.retention
                              ? const Color(0xFFC0392B)
                              : summary.monthlyItem.status == WeeklyFluidStatus.ultrafiltration
                                  ? const Color(0xFF2E7D32)
                                  : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                AnimatedNumberText(
                  number: double.tryParse(_formatAvg(summary.totalChanges, summary.elapsedDays).replaceAll(',', '.')) ?? 0,
                  formatter: (v) => _formatAvg(summary.totalChanges, summary.elapsedDays),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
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
                  itemBuilder: (context, index) => _WeeklyUfTile(
                    item: weeklyItems[index],
                  ),
                );
              },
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

class _WeeklyUfTile extends StatelessWidget {
  final WeeklyFluidSummaryItem item;

  const _WeeklyUfTile({required this.item});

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

class MonthSummaryCard extends StatelessWidget {
  final SessionSummary summary;

  const MonthSummaryCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resumen del mes',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                Chip(label: Text('Cambios: ${summary.sessionsCount}')),
                Chip(label: Text('Drenaje: ${summary.totalDrainage} ml')),
                Chip(label: Text('Infusión: ${summary.totalInfusion} ml')),
                Chip(label: Text('Balance: ${summary.totalBalance} ml')),
              ],
            ),
          ],
        ),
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
                    (year) => DropdownMenuItem(
                      value: year,
                      child: Text(year.toString()),
                    ),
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
            const SizedBox(height: AppSpacing.lg),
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
