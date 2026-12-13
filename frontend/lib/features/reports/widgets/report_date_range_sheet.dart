import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';

enum _RangeShortcut { thisMonth, last2Weeks, last4Weeks, last90Days }

Future<DateTimeRange?> showReportDateRangeSheet(BuildContext context) {
  return showModalBottomSheet<DateTimeRange>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 740),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => const _ReportDateRangeSheet(),
  );
}

class _ReportDateRangeSheet extends StatefulWidget {
  const _ReportDateRangeSheet();

  @override
  State<_ReportDateRangeSheet> createState() => _ReportDateRangeSheetState();
}

class _ReportDateRangeSheetState extends State<_ReportDateRangeSheet> {
  static const int _maxRangeDays = 90;
  static const int _monthsHistoryCount = 24;
  static const double _cellHeight = 36.0;

  final GlobalKey _leftGridKey = GlobalKey();
  final GlobalKey _rightGridKey = GlobalKey();

  late final DateTime _today;
  late final DateTime _currentMonth;
  late final List<DateTime> _availableMonths;
  late DateTime _leftMonth;
  late DateTime _rightMonth;
  late final ValueNotifier<({DateTime? start, DateTime? end})> _rangeNotifier;
  late final ValueNotifier<String?> _warningNotifier;

  _RangeShortcut? _activeShortcut;

  // Mouse drag & touch long-press drag state
  PointerDeviceKind? _lastPointerKind;
  Offset? _pointerDownPos;
  DateTime? _pointerDownDay;
  bool _isDragging = false;
  DateTime? _dragAnchor;
  DateTime? _lastFeedbackDay;

  final DateFormat _monthFormat = DateFormat('MMMM yyyy', 'es');
  final DateFormat _fullDateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _today = DateUtils.dateOnly(DateTime.now());
    _currentMonth = DateTime(_today.year, _today.month);
    _availableMonths = List.generate(
      _monthsHistoryCount,
      (i) => DateTime(_currentMonth.year, _currentMonth.month - i),
    );
    _rangeNotifier = ValueNotifier((start: null, end: null));
    _warningNotifier = ValueNotifier(null);
    _applyShortcut(_RangeShortcut.last4Weeks, notify: false);
  }

  @override
  void dispose() {
    _rangeNotifier.dispose();
    _warningNotifier.dispose();
    super.dispose();
  }

  void _applyShortcut(_RangeShortcut shortcut, {bool notify = true}) {
    late DateTime start;
    late DateTime end;

    switch (shortcut) {
      case _RangeShortcut.thisMonth:
        start = DateTime(_today.year, _today.month, 1);
        end = _today;
        break;
      case _RangeShortcut.last2Weeks:
        end = _today;
        start = _today.subtract(const Duration(days: 13));
        break;
      case _RangeShortcut.last4Weeks:
        end = _today;
        start = _today.subtract(const Duration(days: 27));
        break;
      case _RangeShortcut.last90Days:
        end = _today;
        start = _today.subtract(const Duration(days: _maxRangeDays - 1));
        break;
    }

    final startMonth = DateTime(start.year, start.month);
    final endMonth = DateTime(end.year, end.month);
    final previousMonth = DateTime(end.year, end.month - 1);

    void update() {
      _activeShortcut = shortcut;
      _rightMonth = endMonth;
      _leftMonth = startMonth.isBefore(endMonth)
          ? startMonth
          : (previousMonth.isBefore(_availableMonths.last)
              ? endMonth
              : previousMonth);
    }

    _warningNotifier.value = null;
    _rangeNotifier.value = (start: start, end: end);
    if (notify) {
      setState(update);
    } else {
      update();
    }
  }

  void _clearRange() {
    _isDragging = false;
    _dragAnchor = null;
    _warningNotifier.value = null;
    _rangeNotifier.value = (start: null, end: null);
    setState(() => _activeShortcut = null);
  }

  void _onLeftMonthChanged(DateTime? newMonth) {
    if (newMonth == null) return;
    _warningNotifier.value = null;
    setState(() {
      _leftMonth = newMonth;
      if (_rightMonth.isBefore(newMonth)) {
        _rightMonth = newMonth;
      }
    });
  }

  void _onRightMonthChanged(DateTime? newMonth) {
    if (newMonth == null) return;
    _warningNotifier.value = null;
    setState(() {
      _rightMonth = newMonth;
      if (_leftMonth.isAfter(newMonth)) {
        _leftMonth = newMonth;
      }
    });
  }

  void _onDayTapped(DateTime day, {required bool isLeftPanel}) {
    if (day.isAfter(_today)) return;

    if (_activeShortcut != null) {
      setState(() => _activeShortcut = null);
    }

    final current = _rangeNotifier.value;
    if (current.start == null) {
      _warningNotifier.value = null;
      _rangeNotifier.value = (start: day, end: null);
      return;
    }

    late DateTime s;
    late DateTime e;

    if (current.end == null) {
      // Completing the initial 2-tap range from either panel in any order
      s = current.start!;
      e = day;
    } else if (isLeftPanel) {
      // Adjusting start date on left grid without erasing right grid's end date
      s = day;
      e = current.end!;
    } else {
      // Adjusting end date on right grid without erasing left grid's start date
      s = current.start!;
      e = day;
    }

    if (e.isBefore(s)) {
      final tmp = s;
      s = e;
      e = tmp;
    }

    final daysCount = e.difference(s).inDays + 1;
    if (daysCount > _maxRangeDays) {
      _warningNotifier.value =
          'El rango máximo permitido es de $_maxRangeDays días (se mantuvo el rango actual).';
      return;
    }

    _warningNotifier.value = null;
    _rangeNotifier.value = (start: s, end: e);
  }

  ({DateTime day, bool isLeftPanel})? _resolveDayAtGlobalPos(
    Offset globalPosition,
  ) {
    final panels = [
      (key: _leftGridKey, month: _leftMonth, isLeft: true),
      (key: _rightGridKey, month: _rightMonth, isLeft: false),
    ];

    for (final panel in panels) {
      final box = panel.key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;

      final local = box.globalToLocal(globalPosition);
      if (local.dx < 0 ||
          local.dy < 0 ||
          local.dx >= box.size.width ||
          local.dy >= box.size.height) {
        continue;
      }

      final month = panel.month;
      final firstOfMonth = DateTime(month.year, month.month, 1);
      final leadingEmpty = firstOfMonth.weekday - 1;
      final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
      final rows = ((leadingEmpty + daysInMonth) / 7).ceil();

      final col = (local.dx / (box.size.width / 7)).floor().clamp(0, 6);
      final row = (local.dy / _cellHeight).floor().clamp(0, rows - 1);
      final dayNum = row * 7 + col - leadingEmpty + 1;
      if (dayNum < 1 || dayNum > daysInMonth) return null;

      final day = DateTime(month.year, month.month, dayNum);
      if (day.isAfter(_today)) return null;
      return (day: day, isLeftPanel: panel.isLeft);
    }
    return null;
  }

  void _startDragAt(DateTime anchorDay, {bool haptic = false}) {
    _isDragging = true;
    _dragAnchor = anchorDay;
    _lastFeedbackDay = anchorDay;
    _warningNotifier.value = null;

    if (_activeShortcut != null) {
      setState(() => _activeShortcut = null);
    }

    _rangeNotifier.value = (start: anchorDay, end: anchorDay);
    if (haptic) HapticFeedback.selectionClick();
  }

  void _updateDragAt(Offset globalPos, {bool haptic = false}) {
    final anchor = _dragAnchor;
    if (anchor == null) return;

    final resolved = _resolveDayAtGlobalPos(globalPos);
    if (resolved == null) return;
    final day = resolved.day;

    DateTime s = anchor;
    DateTime e = day;
    bool clipped = false;
    if (e.isBefore(s)) {
      final tmp = s;
      s = e;
      e = tmp;
      if (e.difference(s).inDays + 1 > _maxRangeDays) {
        s = e.subtract(const Duration(days: _maxRangeDays - 1));
        clipped = true;
      }
    } else if (e.difference(s).inDays + 1 > _maxRangeDays) {
      e = s.add(const Duration(days: _maxRangeDays - 1));
      clipped = true;
    }

    _warningNotifier.value = clipped
        ? 'Límite máximo de $_maxRangeDays días alcanzado.'
        : null;

    final current = _rangeNotifier.value;
    if (DateUtils.isSameDay(s, current.start) &&
        DateUtils.isSameDay(e, current.end)) {
      return;
    }

    if (haptic && !DateUtils.isSameDay(day, _lastFeedbackDay)) {
      _lastFeedbackDay = day;
      HapticFeedback.selectionClick();
    }

    _rangeNotifier.value = (start: s, end: e);
  }

  void _endDrag() {
    _isDragging = false;
    _dragAnchor = null;
    _lastFeedbackDay = null;
    _pointerDownPos = null;
    _pointerDownDay = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _lastPointerKind = event.kind;
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryMouseButton) == 0) return;

    _pointerDownPos = event.position;
    _pointerDownDay = _resolveDayAtGlobalPos(event.position)?.day;
    _isDragging = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryMouseButton) == 0) return;

    final downPos = _pointerDownPos;
    final downDay = _pointerDownDay;
    if (downPos == null || downDay == null) return;

    if (!_isDragging) {
      if ((event.position - downPos).distance < 6.0) return;
      _startDragAt(downDay);
    }

    _updateDragAt(event.position);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;

    if (_isDragging) {
      _endDrag();
      return;
    }

    final downDay = _pointerDownDay;
    final upResolved = _resolveDayAtGlobalPos(event.position);
    _pointerDownPos = null;
    _pointerDownDay = null;
    if (downDay != null &&
        upResolved != null &&
        DateUtils.isSameDay(downDay, upResolved.day)) {
      _onDayTapped(upResolved.day, isLeftPanel: upResolved.isLeftPanel);
    }
  }

  String _formatMonthTitle(DateTime m) {
    final text = _monthFormat.format(m);
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.92;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Seleccionar período del reporte',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Atajos rápidos',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<({DateTime? start, DateTime? end})>(
                    valueListenable: _rangeNotifier,
                    builder: (context, range, _) {
                      if (range.start == null) return const SizedBox.shrink();
                      return TextButton.icon(
                        onPressed: _clearRange,
                        icon: const Icon(Icons.clear_all, size: 18),
                        label: const Text('Limpiar'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in const [
                    (shortcut: _RangeShortcut.thisMonth, label: 'Último mes'),
                    (shortcut: _RangeShortcut.last2Weeks, label: 'Últimas 2 semanas'),
                    (shortcut: _RangeShortcut.last4Weeks, label: 'Últimas 4 semanas'),
                    (shortcut: _RangeShortcut.last90Days, label: 'Últimos 90 días'),
                  ])
                    ChoiceChip(
                      label: Text(option.label),
                      selected: _activeShortcut == option.shortcut,
                      backgroundColor: scheme.surface,
                      selectedColor: scheme.secondaryContainer,
                      checkmarkColor: scheme.onSecondaryContainer,
                      labelStyle: (Theme.of(context).textTheme.labelMedium ??
                              const TextStyle(fontSize: 12))
                          .copyWith(
                        color: _activeShortcut == option.shortcut
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => _applyShortcut(option.shortcut),
                    ),
                ],
              ),
              const Divider(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 560;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Listener(
                      onPointerDown: _handlePointerDown,
                      onPointerMove: _handlePointerMove,
                      onPointerUp: _handlePointerUp,
                      onPointerCancel: (_) => _endDrag(),
                      child: GestureDetector(
                        onLongPressStart: (details) {
                          final resolved =
                              _resolveDayAtGlobalPos(details.globalPosition);
                          if (resolved != null) {
                            _startDragAt(resolved.day, haptic: true);
                          }
                        },
                        onLongPressMoveUpdate: (details) {
                          if (_isDragging) {
                            _updateDragAt(details.globalPosition, haptic: true);
                          }
                        },
                        onLongPressEnd: (_) => _endDrag(),
                        child: Container(
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: scheme.outlineVariant.withValues(alpha: 0.6),
                            ),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: isWide
                              ? IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: _buildCalendarPanel(
                                          context: context,
                                          prefixLabel: 'Desde:',
                                          month: _leftMonth,
                                          gridKey: _leftGridKey,
                                          dropdownKey: const ValueKey('dropdown_from_month'),
                                          onMonthChanged: _onLeftMonthChanged,
                                        ),
                                      ),
                                      VerticalDivider(
                                        width: 24,
                                        thickness: 1,
                                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                                      ),
                                      Expanded(
                                        child: _buildCalendarPanel(
                                          context: context,
                                          prefixLabel: 'Hasta:',
                                          month: _rightMonth,
                                          gridKey: _rightGridKey,
                                          dropdownKey: const ValueKey('dropdown_to_month'),
                                          onMonthChanged: _onRightMonthChanged,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Column(
                                  children: [
                                    _buildCalendarPanel(
                                      context: context,
                                      prefixLabel: 'Desde:',
                                      month: _leftMonth,
                                      gridKey: _leftGridKey,
                                      dropdownKey: const ValueKey('dropdown_from_month'),
                                      onMonthChanged: _onLeftMonthChanged,
                                    ),
                                    Divider(
                                      height: 20,
                                      thickness: 1,
                                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                                    ),
                                    _buildCalendarPanel(
                                      context: context,
                                      prefixLabel: 'Hasta:',
                                      month: _rightMonth,
                                      gridKey: _rightGridKey,
                                      dropdownKey: const ValueKey('dropdown_to_month'),
                                      onMonthChanged: _onRightMonthChanged,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              ValueListenableBuilder<String?>(
                valueListenable: _warningNotifier,
                builder: (context, warning, _) {
                  if (warning == null) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: scheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            warning,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => _warningNotifier.value = null,
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              ValueListenableBuilder<({DateTime? start, DateTime? end})>(
                valueListenable: _rangeNotifier,
                builder: (context, range, _) {
                  final hasStart = range.start != null;
                  final hasEnd = range.end != null;
                  final canSubmit = hasStart;
                  final effectiveStart = range.start;
                  final effectiveEnd = range.end ?? range.start;
                  final totalDays = (effectiveStart != null && effectiveEnd != null)
                      ? effectiveEnd.difference(effectiveStart).inDays + 1
                      : 0;

                  String summaryText;
                  if (hasStart && hasEnd) {
                    summaryText =
                        '${_fullDateFormat.format(effectiveStart!)} – ${_fullDateFormat.format(effectiveEnd!)} · $totalDays ${totalDays == 1 ? 'día' : 'días'}';
                  } else if (hasStart) {
                    summaryText =
                        'Extremo seleccionado: ${_fullDateFormat.format(effectiveStart!)} · Tocá la otra fecha o aplicá 1 día';
                  } else {
                    summaryText =
                        'Tocá dos fechas (en cualquier orden) o arrastrá entre ambos calendarios · máx. $_maxRangeDays días';
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            summaryText,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      FilledButton(
                        onPressed: canSubmit
                            ? () => Navigator.of(context).pop(
                                  DateTimeRange(
                                    start: effectiveStart!,
                                    end: effectiveEnd!,
                                  ),
                                )
                            : null,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 14,
                          ),
                        ),
                        child: const Text('Generar PDF'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarPanel({
    required BuildContext context,
    required String prefixLabel,
    required DateTime month,
    required GlobalKey gridKey,
    required Key dropdownKey,
    required ValueChanged<DateTime?> onMonthChanged,
  }) {
    final scheme = Theme.of(context).colorScheme;
    const weekdays = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final leadingEmpty = firstOfMonth.weekday - 1;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final rows = ((leadingEmpty + daysInMonth) / 7).ceil();

    final panelPrefix = prefixLabel.startsWith('Desde') ? 'from' : 'to';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              prefixLabel,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: PopupMenuButton<DateTime>(
                key: dropdownKey,
                initialValue: month,
                position: PopupMenuPosition.under,
                constraints: const BoxConstraints(
                  minWidth: 160,
                  maxWidth: 200,
                  maxHeight: 220,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                tooltip: 'Cambiar mes',
                onSelected: onMonthChanged,
                itemBuilder: (context) => _availableMonths
                    .map(
                      (m) => PopupMenuItem<DateTime>(
                        value: m,
                        height: 36,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _formatMonthTitle(m),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight:
                                      m == month ? FontWeight.w700 : FontWeight.w500,
                                  color: m == month
                                      ? scheme.primary
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                            if (m == month)
                              Icon(
                                Icons.check,
                                size: 16,
                                color: scheme.primary,
                              ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _formatMonthTitle(month),
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 18,
                        color: scheme.onSurface,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: weekdays
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 4),
        ValueListenableBuilder<({DateTime? start, DateTime? end})>(
          valueListenable: _rangeNotifier,
          builder: (context, range, _) {
            final rangeStart = range.start;
            final rangeEnd = range.end;
            final hasCompleteRange = rangeStart != null && rangeEnd != null;
            final hasMultiDayRange =
                hasCompleteRange && !DateUtils.isSameDay(rangeStart, rangeEnd);
            final bandColor = scheme.primary.withValues(alpha: 0.10);

            return Container(
              key: gridKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int r = 0; r < rows; r++)
                    SizedBox(
                      height: _cellHeight,
                      child: Row(
                        children: List.generate(7, (c) {
                          final cellIndex = r * 7 + c;
                          final dayNum = cellIndex - leadingEmpty + 1;
                          if (dayNum < 1 || dayNum > daysInMonth) {
                            return const Expanded(child: SizedBox.shrink());
                          }

                          final day = DateTime(month.year, month.month, dayNum);
                          final isDisabled = day.isAfter(_today);
                          final isToday = DateUtils.isSameDay(day, _today);
                          final isStart =
                              rangeStart != null &&
                              DateUtils.isSameDay(day, rangeStart);
                          final isEnd =
                              rangeEnd != null &&
                              DateUtils.isSameDay(day, rangeEnd);
                          final isInRange =
                              hasCompleteRange &&
                              !day.isBefore(rangeStart) &&
                              !day.isAfter(rangeEnd);

                          final bool isEndpoint = isStart || isEnd;

                          final Color textColor;
                          if (isDisabled) {
                            textColor = scheme.onSurface.withValues(alpha: 0.25);
                          } else if (isEndpoint) {
                            textColor = scheme.onPrimary;
                          } else if (hasCompleteRange && !isInRange) {
                            // Dim days outside the active range, matching the reference style
                            textColor = scheme.onSurface.withValues(alpha: 0.35);
                          } else {
                            textColor = scheme.onSurface;
                          }

                          final FontWeight fontWeight;
                          if (isEndpoint || (hasCompleteRange && isInRange)) {
                            fontWeight = FontWeight.w700;
                          } else {
                            fontWeight = FontWeight.w500;
                          }

                          return Expanded(
                            child: GestureDetector(
                              key: ValueKey(
                                'panel_${panelPrefix}_day_${day.year}_${day.month}_${day.day}',
                              ),
                              behavior: HitTestBehavior.opaque,
                              onTap: isDisabled
                                  ? null
                                  : () {
                                      if (_lastPointerKind ==
                                          PointerDeviceKind.mouse) {
                                        return;
                                      }
                                      if (!_isDragging) {
                                        _onDayTapped(
                                          day,
                                          isLeftPanel: panelPrefix == 'from',
                                        );
                                      }
                                    },
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (hasMultiDayRange && isInRange)
                                    Positioned.fill(
                                      top: 2,
                                      bottom: 2,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: isStart
                                                    ? Colors.transparent
                                                    : bandColor,
                                                borderRadius: (c == 0 ||
                                                        dayNum == 1)
                                                    ? const BorderRadius.horizontal(
                                                        left: Radius.circular(16),
                                                      )
                                                    : BorderRadius.zero,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: isEnd
                                                    ? Colors.transparent
                                                    : bandColor,
                                                borderRadius: (c == 6 ||
                                                        dayNum == daysInMonth)
                                                    ? const BorderRadius.horizontal(
                                                        right: Radius.circular(16),
                                                      )
                                                    : BorderRadius.zero,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isEndpoint ? scheme.primary : null,
                                      shape: BoxShape.circle,
                                      border: (isToday && !isEndpoint)
                                          ? Border.all(
                                              color: scheme.primary,
                                              width: 1.3,
                                            )
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '$dayNum',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: fontWeight,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
