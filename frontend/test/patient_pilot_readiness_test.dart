import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/features/auth/models/me_response.dart';
import 'package:frontend_dialysis_record/features/patients/views/patient_register_screen.dart';

void main() {
  test('MeResponse parses linkedDoctors cleanly', () {
    final me = MeResponse.fromJson({
      'id': 'p-1',
      'role': 'PATIENT',
      'doctorName': 'María Gómez',
      'linkedDoctors': [
        {'id': 'doc-1', 'name': 'María', 'surname': 'Gómez'},
        {'id': '', 'name': 'Inválido', 'surname': ''},
      ],
    });

    expect(me.linkedDoctors.length, 1);
    expect(me.linkedDoctors.first.id, 'doc-1');
    expect(me.linkedDoctors.first.fullName, 'María Gómez');
    expect(me.toJson()['linkedDoctors'], [
      {'id': 'doc-1', 'name': 'María', 'surname': 'Gómez'},
    ]);
  });

  testWidgets('PatientRegisterScreen requires consent checkbox before submit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: PatientRegisterScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consentimiento y aviso clínico'), findsOneWidget);

    final registerButton = find.text('Registrar');
    await tester.ensureVisible(registerButton);
    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Debés aceptar el consentimiento y el aviso clínico para registrarte.',
      ),
      findsOneWidget,
    );
  });
}
