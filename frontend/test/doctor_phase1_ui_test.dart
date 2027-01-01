import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/features/auth/models/me_response.dart';
import 'package:frontend_dialysis_record/features/doctors/providers/doctor_providers.dart';
import 'package:frontend_dialysis_record/features/doctors/views/patient_detail_for_doctor_screen.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/clinical_baseline_editor_dialog.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/clinical_baseline_header_banner.dart';
import 'package:frontend_dialysis_record/features/doctors/views/widgets/observations_timeline_panel.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';
import 'package:frontend_dialysis_record/features/patients/providers/patient_providers.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  MeResponse buildPatient({BagBrand brand = BagBrand.nefra}) => MeResponse(
        id: 'pat-1',
        role: 'PATIENT',
        name: 'Lucía',
        surname: 'Pérez',
        dni: '33444555',
        email: 'lucia@example.com',
        dateOfBirth: '1984-05-10',
        bagBrand: brand,
      );

  PatientClinicalSummary buildClinicalSummary({BagBrand brand = BagBrand.nefra}) {
    return PatientClinicalSummary(
      patientId: 'pat-1',
      ageYears: 42,
      bagBrand: brand,
      asOfDate: '2026-04-30',
      snapshot: {
        ClinicalMetricType.dryWeight: const PatientClinicalEntry(
          id: 'e-1',
          metricType: ClinicalMetricType.dryWeight,
          recordedDate: '2026-04-02',
          primaryValue: 64.5,
        ),
        ClinicalMetricType.bloodPressure: const PatientClinicalEntry(
          id: 'e-2',
          metricType: ClinicalMetricType.bloodPressure,
          recordedDate: '2026-04-02',
          primaryValue: 125,
          secondaryValue: 80,
        ),
        ClinicalMetricType.targetDailyUf: const PatientClinicalEntry(
          id: 'e-3',
          metricType: ClinicalMetricType.targetDailyUf,
          recordedDate: '2026-04-01',
          primaryValue: -800,
        ),
      },
    );
  }

  List<SessionDto> buildSessions() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    return [
      SessionDto(
        id: 's-1',
        patientId: 'pat-1',
        date: '$y-$m-02',
        clinicalDate: '$y-$m-02',
        hour: '08:00:00',
        bag: 1,
        concentration: 1.5,
        infusion: 2000,
        drainage: 2350,
        partial: -350,
        observations: 'Dolor abdominal leve durante el drenaje',
        severityLevel: 1,
        createdAt: '${y}-${m}-02T11:30:00Z',
      ),
      SessionDto(
        id: 's-2',
        patientId: 'pat-1',
        date: '$y-$m-03',
        clinicalDate: '$y-$m-03',
        hour: '12:00:00',
        bag: 2,
        concentration: 2.3,
        infusion: 2000,
        drainage: 2200,
        partial: -200,
        observations: 'Poca fibrina en línea',
        severityLevel: 2,
        createdAt: '${y}-${m}-03T15:10:00Z',
      ),
    ];
  }

  testWidgets(
    'PatientDetailForDoctorScreen renders severity badge and starts Historial colapsado',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final patient = buildPatient();
      final summary = buildClinicalSummary();
      final sessions = buildSessions();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            doctorPatientsProvider.overrideWith((ref) async => [patient]),
            monthSessionsProvider.overrideWith((ref, _) async => sessions),
            nextMonthCarryoverSessionsProvider.overrideWith(
              (ref, _) async => const <SessionDto>[],
            ),
            auditBoundarySessionsProvider.overrideWith(
              (ref, _) async => sessions,
            ),
            patientClinicalSummaryProvider.overrideWith(
              (ref, _) async => summary,
            ),
          ],
          child: const MaterialApp(
            home: PatientDetailForDoctorScreen(patientId: 'pat-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Badge muestra 2! en rojo (por Nivel 1 dolor)
      expect(find.text('2!'), findsOneWidget);
      final badge = tester.widget<Badge>(find.byType(Badge).first);
      expect(badge.isLabelVisible, isTrue);
      expect(badge.backgroundColor, AppColors.error);

      // Historial de cambios inicia colapsado por defecto
      expect(find.text('Historial de cambios'), findsOneWidget);
      expect(
        find.textContaining('Historial colapsado (2 cambios)'),
        findsOneWidget,
      );
      expect(find.text('Cambios: 1'), findsNothing);

      // Al tocar Historial de cambios se despliegan las jornadas
      await tester.ensureVisible(find.text('Historial de cambios'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Historial de cambios'));
      await tester.pumpAndSettle();

      expect(find.text('Cambios: 1'), findsNWidgets(2));
    },
  );

  testWidgets(
    'PatientDetailForDoctorScreen hides Badge when there are 0 observations',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final patient = buildPatient();
      final summary = buildClinicalSummary();
      final noObsSessions = [
        SessionDto(
          id: 's-1',
          patientId: 'pat-1',
          date: '2026-04-02',
          clinicalDate: '2026-04-02',
          hour: '08:00:00',
          bag: 1,
          concentration: 1.5,
          infusion: 2000,
          drainage: 2350,
          partial: -350,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            doctorPatientsProvider.overrideWith((ref) async => [patient]),
            monthSessionsProvider.overrideWith(
              (ref, _) async => noObsSessions,
            ),
            nextMonthCarryoverSessionsProvider.overrideWith(
              (ref, _) async => const <SessionDto>[],
            ),
            auditBoundarySessionsProvider.overrideWith(
              (ref, _) async => noObsSessions,
            ),
            patientClinicalSummaryProvider.overrideWith(
              (ref, _) async => summary,
            ),
          ],
          child: const MaterialApp(
            home: PatientDetailForDoctorScreen(patientId: 'pat-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badge = tester.widget<Badge>(find.byType(Badge).first);
      expect(badge.isLabelVisible, isFalse);
    },
  );

  testWidgets(
    'ObservationsTimelinePanel sorts descending and filters Nivel 1 critical alerts',
    (tester) async {
      final sessions = [
        SessionDto(
          id: 'o-1',
          date: '2026-04-10',
          clinicalDate: '2026-04-10',
          hour: '09:00:00',
          observations: 'Dolor intenso',
          severityLevel: 1,
        ),
        SessionDto(
          id: 'o-2',
          date: '2026-04-20',
          clinicalDate: '2026-04-20',
          hour: '14:00:00',
          observations: 'Sin molestias',
          severityLevel: 3,
        ),
        SessionDto(
          id: 'o-3',
          date: '2026-04-15',
          clinicalDate: '2026-04-15',
          hour: '11:00:00',
          observations: 'Presencia de fibrina',
          severityLevel: 2,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ObservationsTimelinePanel(sessions: sessions),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Observaciones Clínicas (3)'), findsOneWidget);
      expect(find.text('Críticas (1)'), findsOneWidget);
      expect(find.text('Advertencias (1)'), findsOneWidget);

      // Verificar orden descendente: 20/04 aparece antes que 10/04
      final topSinMolestias = tester.getTopLeft(find.text('Sin molestias')).dy;
      final topDolor = tester.getTopLeft(find.text('Dolor intenso')).dy;
      expect(topSinMolestias, lessThan(topDolor));

      // Filtrar por Críticas
      await tester.tap(find.text('Críticas (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Dolor intenso'), findsOneWidget);
      expect(find.text('Presencia de fibrina'), findsNothing);
      expect(find.text('Sin molestias'), findsNothing);
    },
  );

  testWidgets(
    'ClinicalBaselineHeaderBanner renders Baxter summary and opens 3-tab baseline modal',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final patient = buildPatient(brand: BagBrand.baxter);
      final summary = buildClinicalSummary(brand: BagBrand.baxter);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => ClinicalBaselineHeaderBanner(
                  patient: patient,
                  summaryAsync: AsyncValue.data(summary),
                  selectedMonth: DateTime(2026, 4),
                  onEditBaseline: () {
                    showClinicalBaselineEditorDialog(
                      context,
                      ref: ref,
                      patientId: 'pat-1',
                      initialSummary: summary,
                      initialBrand: BagBrand.baxter,
                    );
                  },
                  onViewEvolution: () {},
                  onMetricTap: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lucía Pérez'), findsOneWidget);
      expect(find.text('42 años'), findsOneWidget);
      expect(find.text('Esquema: Baxter (1,5% / 2,5% / 4,25%)'), findsOneWidget);
      expect(find.text('64,5 kg'), findsOneWidget);
      expect(find.text('125/80 mmHg'), findsOneWidget);
      expect(find.text('-800 ml/d'), findsOneWidget);

      await tester.tap(find.text('Cargar control / Ficha'));
      await tester.pumpAndSettle();

      expect(find.text('Control Periódico'), findsOneWidget);
      expect(find.text('Parámetros y Catéter'), findsOneWidget);
      expect(find.text('Eventos Infecciosos'), findsOneWidget);
    },
  );
}
