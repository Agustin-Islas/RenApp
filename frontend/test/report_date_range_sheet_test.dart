import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:frontend_dialysis_record/core/design/app_colors.dart';
import 'package:frontend_dialysis_record/core/design/app_theme.dart';
import 'package:frontend_dialysis_record/features/reports/widgets/report_date_range_sheet.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  Future<void> openSheet(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showReportDateRangeSheet(context),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('Shortcuts including Últimos 90 días and Limpiar work cleanly', (tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await openSheet(tester);

    final fmt = DateFormat('dd/MM/yyyy');
    final today = DateUtils.dateOnly(DateTime.now());
    final start90 = today.subtract(const Duration(days: 89));

    await tester.tap(find.text('Últimos 90 días'));
    await tester.pumpAndSettle();

    expect(
      find.text('${fmt.format(start90)} – ${fmt.format(today)} · 90 días'),
      findsOneWidget,
    );

    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Tocá dos fechas'),
      findsOneWidget,
    );
  });

  testWidgets('Dual side-by-side picker supports From/To dropdowns, end-then-start tap, and mouse drag across panels', (tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await openSheet(tester);

    expect(find.text('Desde:'), findsOneWidget);
    expect(find.text('Hasta:'), findsOneWidget);

    final today = DateUtils.dateOnly(DateTime.now());
    final fmt = DateFormat('dd/MM/yyyy');
    final prevMonth = DateTime(today.year, today.month - 1);
    final prevMonthLastDay = DateUtils.getDaysInMonth(prevMonth.year, prevMonth.month);

    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();

    // 1. Tap end first on right panel (today), then start on left panel (prevMonth day 18)
    final rightTodayFinder = find.byKey(
      ValueKey('panel_to_day_${today.year}_${today.month}_${today.day}'),
    );
    final leftDay18Finder = find.byKey(
      ValueKey('panel_from_day_${prevMonth.year}_${prevMonth.month}_18'),
    );

    await tester.tap(rightTodayFinder);
    await tester.pumpAndSettle();
    await tester.tap(leftDay18Finder);
    await tester.pumpAndSettle();

    final expectedStart = DateTime(prevMonth.year, prevMonth.month, 18);
    final expectedEnd = today;
    final expectedDays = expectedEnd.difference(expectedStart).inDays + 1;

    expect(
      find.text('${fmt.format(expectedStart)} – ${fmt.format(expectedEnd)} · $expectedDays días'),
      findsOneWidget,
    );

    // 1b. Adjust start on left panel (day 20) without clearing end on right panel (today)
    final leftDay20Finder = find.byKey(
      ValueKey('panel_from_day_${prevMonth.year}_${prevMonth.month}_20'),
    );
    await tester.tap(leftDay20Finder);
    await tester.pumpAndSettle();

    final adjustedStart = DateTime(prevMonth.year, prevMonth.month, 20);
    final adjustedDays1 = expectedEnd.difference(adjustedStart).inDays + 1;
    expect(
      find.text('${fmt.format(adjustedStart)} – ${fmt.format(expectedEnd)} · $adjustedDays1 días'),
      findsOneWidget,
    );

    // 1c. Adjust end on right panel without clearing start on left panel (day 20)
    final fmtMonth = DateFormat('MMMM yyyy', 'es');
    late final DateTime adjustedEnd;
    if (today.day > 1) {
      adjustedEnd = DateTime(today.year, today.month, today.day - 1);
      final rightDayFinder = find.byKey(
        ValueKey('panel_to_day_${adjustedEnd.year}_${adjustedEnd.month}_${adjustedEnd.day}'),
      );
      await tester.tap(rightDayFinder);
      await tester.pumpAndSettle();
    } else {
      adjustedEnd = DateTime(prevMonth.year, prevMonth.month, 28);
      await tester.tap(find.byKey(const ValueKey('dropdown_to_month')));
      await tester.pumpAndSettle();
      final prevLabel = fmtMonth.format(prevMonth);
      final capPrevLabel = prevLabel[0].toUpperCase() + prevLabel.substring(1);
      await tester.tap(find.text(capPrevLabel).last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          ValueKey('panel_to_day_${adjustedEnd.year}_${adjustedEnd.month}_28'),
        ),
      );
      await tester.pumpAndSettle();
    }

    final adjustedDays2 = adjustedEnd.difference(adjustedStart).inDays + 1;
    expect(
      find.text('${fmt.format(adjustedStart)} – ${fmt.format(adjustedEnd)} · $adjustedDays2 días'),
      findsOneWidget,
    );

    // 1d. Selecting > 90 days keeps current range and displays inline warning inside the sheet
    final fourMonthsAgo = DateTime(today.year, today.month - 4);
    await tester.tap(find.byKey(const ValueKey('dropdown_from_month')));
    await tester.pumpAndSettle();
    final targetLabel = fmtMonth.format(fourMonthsAgo);
    final capTargetLabel =
        targetLabel[0].toUpperCase() + targetLabel.substring(1);
    await tester.tap(find.text(capTargetLabel).last);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(
        ValueKey('panel_from_day_${fourMonthsAgo.year}_${fourMonthsAgo.month}_1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('El rango máximo permitido es de 90 días (se mantuvo el rango actual).'),
      findsOneWidget,
    );
    expect(
      find.text('${fmt.format(adjustedStart)} – ${fmt.format(adjustedEnd)} · $adjustedDays2 días'),
      findsOneWidget,
    );

    // 2. Reset left month to prevMonth via shortcut, clear, and drag continuously with mouse
    await tester.tap(find.text('Últimas 4 semanas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();

    final rightDay1Finder = find.byKey(
      ValueKey('panel_to_day_${today.year}_${today.month}_1'),
    );
    final leftLastDayFinder = find.byKey(
      ValueKey('panel_from_day_${prevMonth.year}_${prevMonth.month}_$prevMonthLastDay'),
    );

    final startCenter = tester.getCenter(rightDay1Finder);
    final endCenter = tester.getCenter(leftLastDayFinder);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: startCenter);
    await gesture.down(startCenter);
    await tester.pump();
    await gesture.moveTo(endCenter);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final dragStart = DateTime(prevMonth.year, prevMonth.month, prevMonthLastDay);
    final dragEnd = DateTime(today.year, today.month, 1);
    final dragDays = dragEnd.difference(dragStart).inDays + 1;

    expect(
      find.text('${fmt.format(dragStart)} – ${fmt.format(dragEnd)} · $dragDays días'),
      findsOneWidget,
    );
  });

  testWidgets('Stacks From and To calendars cleanly on narrow mobile screen without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await openSheet(tester);

    expect(find.text('Desde:'), findsOneWidget);
    expect(find.text('Hasta:'), findsOneWidget);
    expect(find.text('Generar PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shortcut ChoiceChips render readable dark label colors under AppTheme.light', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showReportDateRangeSheet(context),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    final selectedStyle = DefaultTextStyle.of(
      tester.element(find.text('Últimas 4 semanas')),
    ).style;
    final unselectedStyle = DefaultTextStyle.of(
      tester.element(find.text('Último mes')),
    ).style;

    expect(selectedStyle.color, equals(AppColors.onSecondaryContainer));
    expect(unselectedStyle.color, equals(AppColors.onSurface));
  });
}
