import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/auth/views/login_screen.dart';

void main() {
  Future<void> pumpLoginAtSize(
    WidgetTester tester,
    Size size, {
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    addTearDown(() {
      FlutterError.onError = previousOnError;
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      errors,
      isEmpty,
      reason: 'Expected zero layout/overflow errors at $size (scale $textScale)',
    );
    expect(find.text('RenApp'), findsOneWidget);
    expect(find.text('Paciente'), findsOneWidget);
    expect(find.text('Profesional'), findsOneWidget);
  }

  testWidgets('LoginScreen fits cleanly on iPhone 16 (393x852)', (tester) async {
    await pumpLoginAtSize(tester, const Size(393, 852));
  });

  testWidgets('LoginScreen fits cleanly on compact mobile (360x780)', (tester) async {
    await pumpLoginAtSize(tester, const Size(360, 780));
  });

  testWidgets('LoginScreen wraps cleanly on narrow screen (320x568) with 1.2x text scale', (tester) async {
    await pumpLoginAtSize(tester, const Size(320, 568), textScale: 1.2);
  });
}
