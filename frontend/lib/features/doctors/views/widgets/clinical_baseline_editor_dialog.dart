import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:frontend_dialysis_record/core/design/design.dart';
import 'package:frontend_dialysis_record/core/providers/providers.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/core/widgets/widgets.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';

Future<bool> showClinicalBaselineEditorDialog(
  BuildContext context, {
  required WidgetRef ref,
  required String patientId,
  PatientClinicalSummary? initialSummary,
  BagBrand initialBrand = BagBrand.nefra,
  DateTime? suggestedDate,
  int initialTabIndex = 0,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _ClinicalBaselineEditorDialog(
      ref: ref,
      patientId: patientId,
      initialSummary: initialSummary,
      initialBrand: initialBrand,
      suggestedDate: suggestedDate,
      initialTabIndex: initialTabIndex,
    ),
  );
  return saved == true;
}

Future<bool> showBagBrandAndTargetDialog(
  BuildContext context, {
  required WidgetRef ref,
  required String patientId,
  required BagBrand currentBrand,
  int? currentTargetUfMl,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => _BagBrandAndTargetDialog(
      ref: ref,
      patientId: patientId,
      currentBrand: currentBrand,
      currentTargetUfMl: currentTargetUfMl,
    ),
  );
  return saved == true;
}

class _ClinicalBaselineEditorDialog extends StatefulWidget {
  final WidgetRef ref;
  final String patientId;
  final PatientClinicalSummary? initialSummary;
  final BagBrand initialBrand;
  final DateTime? suggestedDate;
  final int initialTabIndex;

  const _ClinicalBaselineEditorDialog({
    required this.ref,
    required this.patientId,
    required this.initialSummary,
    required this.initialBrand,
    required this.suggestedDate,
    required this.initialTabIndex,
  });

  @override
  State<_ClinicalBaselineEditorDialog> createState() =>
      _ClinicalBaselineEditorDialogState();
}

class _ClinicalBaselineEditorDialogState
    extends State<_ClinicalBaselineEditorDialog>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late final TabController _tabController;

  // Control Periódico
  late DateTime _controlDate;
  final _weightCtrl = TextEditingController();
  final _systolicCtrl = TextEditingController();
  final _diastolicCtrl = TextEditingController();
  final _piaCtrl = TextEditingController();
  final _targetUfCtrl = TextEditingController();

  // Parámetros y Catéter
  late BagBrand _bagBrand;
  DateTime? _ktvDate;
  final _ktvCtrl = TextEditingController();
  DateTime? _petDate;
  PetTransportType? _petType;
  DateTime? _catheterDate;
  final _catheterNotesCtrl = TextEditingController();
  DateTime? _extensorDate;
  final _extensorNotesCtrl = TextEditingController();

  // Eventos Infecciosos
  bool _registerPeritonitis = false;
  late DateTime _peritonitisDate;
  final _peritonitisGermCtrl = TextEditingController();
  final _peritonitisNotesCtrl = TextEditingController();

  bool _registerTunnelitis = false;
  late DateTime _tunnelitisDate;
  final _tunnelitisNotesCtrl = TextEditingController();

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    final now = DateUtils.dateOnly(DateTime.now());
    final suggested = widget.suggestedDate != null
        ? DateUtils.dateOnly(widget.suggestedDate!)
        : now;
    _controlDate = suggested.isAfter(now) ? now : suggested;
    _peritonitisDate = _controlDate;
    _tunnelitisDate = _controlDate;
    _bagBrand = widget.initialSummary?.bagBrand ?? widget.initialBrand;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _weightCtrl.dispose();
    _systolicCtrl.dispose();
    _diastolicCtrl.dispose();
    _piaCtrl.dispose();
    _targetUfCtrl.dispose();
    _ktvCtrl.dispose();
    _catheterNotesCtrl.dispose();
    _extensorNotesCtrl.dispose();
    _peritonitisGermCtrl.dispose();
    _peritonitisNotesCtrl.dispose();
    _tunnelitisNotesCtrl.dispose();
    super.dispose();
  }

  double? _parseNum(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final safeInitial = initial.isAfter(now) ? now : initial;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('es', 'ES'),
      initialDate: safeInitial,
      firstDate: DateTime(1995),
      lastDate: now,
    );
    if (picked != null) {
      onSelected(DateUtils.dateOnly(picked));
    }
  }

  String _fmtDate(DateTime? d) =>
      d == null ? 'Sin seleccionar' : DateFormat('dd/MM/yyyy').format(d);

  String? _hintFor(ClinicalMetricType type) {
    final entry = widget.initialSummary?.snapshot[type];
    if (entry == null) return null;
    return 'Actual: ${entry.formattedValue()} (${entry.recordedDate})';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final entries = <ClinicalEntryInput>[];

    final weight = _parseNum(_weightCtrl.text);
    if (weight != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.dryWeight,
          recordedDate: _controlDate,
          primaryValue: weight,
        ),
      );
    }

    final sys = _parseNum(_systolicCtrl.text);
    final dia = _parseNum(_diastolicCtrl.text);
    if (sys != null || dia != null) {
      if (sys == null || dia == null) {
        AppSnackBar.error(
          context,
          'Completá tanto sistólica como diastólica para registrar la presión arterial.',
        );
        return;
      }
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.bloodPressure,
          recordedDate: _controlDate,
          primaryValue: sys,
          secondaryValue: dia,
        ),
      );
    }

    final pia = _parseNum(_piaCtrl.text);
    if (pia != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.pia,
          recordedDate: _controlDate,
          primaryValue: pia,
        ),
      );
    }

    final ufRaw = _parseNum(_targetUfCtrl.text);
    if (ufRaw != null) {
      // RenApp representa extracción positiva de UF con signo negativo (infusión - drenaje < 0).
      final normalizedUf = ufRaw > 0 ? -ufRaw : ufRaw;
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.targetDailyUf,
          recordedDate: _controlDate,
          primaryValue: normalizedUf,
        ),
      );
    }

    final ktv = _parseNum(_ktvCtrl.text);
    if (ktv != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.ktv,
          recordedDate: _ktvDate ?? _controlDate,
          primaryValue: ktv,
        ),
      );
    }

    if (_petType != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.pet,
          recordedDate: _petDate ?? _controlDate,
          categoryValue: _petType!.apiValue,
        ),
      );
    }

    if (_catheterDate != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.catheterPlacement,
          recordedDate: _catheterDate!,
          textValue: _catheterNotesCtrl.text.trim(),
        ),
      );
    }

    if (_extensorDate != null) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.extensorChange,
          recordedDate: _extensorDate!,
          textValue: _extensorNotesCtrl.text.trim(),
        ),
      );
    }

    if (_registerPeritonitis) {
      if (_peritonitisGermCtrl.text.trim().isEmpty &&
          _peritonitisNotesCtrl.text.trim().isEmpty) {
        AppSnackBar.error(
          context,
          'Indicá el germen o sensibilidad para registrar el episodio de peritonitis.',
        );
        return;
      }
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.peritonitis,
          recordedDate: _peritonitisDate,
          categoryValue: _peritonitisGermCtrl.text.trim(),
          textValue: _peritonitisNotesCtrl.text.trim(),
        ),
      );
    }

    if (_registerTunnelitis) {
      entries.add(
        ClinicalEntryInput(
          metricType: ClinicalMetricType.tunnelitis,
          recordedDate: _tunnelitisDate,
          textValue: _tunnelitisNotesCtrl.text.trim(),
        ),
      );
    }

    final initialBrand =
        widget.initialSummary?.bagBrand ?? widget.initialBrand;
    final brandChanged = _bagBrand != initialBrand;

    if (entries.isEmpty && !brandChanged) {
      AppSnackBar.info(
        context,
        'No ingresaste nuevos registros ni cambios para guardar.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.ref.read(patientControllerProvider).addClinicalEntries(
            patientId: widget.patientId,
            bagBrand: brandChanged ? _bagBrand : null,
            entries: entries,
          );
      if (mounted) {
        AppSnackBar.success(context, 'Ficha clínica actualizada');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(
          context,
          e,
          'No se pudo guardar la ficha clínica.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final infections = [
      ...(widget.initialSummary?.entriesFor(ClinicalMetricType.peritonitis) ??
          const <PatientClinicalEntry>[]),
      ...(widget.initialSummary?.entriesFor(ClinicalMetricType.tunnelitis) ??
          const <PatientClinicalEntry>[]),
    ]..sort((a, b) => b.recordedDate.compareTo(a.recordedDate));

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.panelRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
                child: Row(
                  children: [
                    const Icon(
                      PhosphorIconsRegular.clipboardText,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cargar Control / Ficha Clínica Basal',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Cada carga queda guardada en el historial evolutivo según su fecha real.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: const Icon(PhosphorIconsRegular.x),
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Control Periódico'),
                  Tab(text: 'Parámetros y Catéter'),
                  Tab(text: 'Eventos Infecciosos'),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 0: Control Periódico
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DateSelectorField(
                            label: 'Fecha de medición / control',
                            valueText: _fmtDate(_controlDate),
                            onTap: () => _pickDate(
                              initial: _controlDate,
                              onSelected: (d) =>
                                  setState(() => _controlDate = d),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Peso seco (kg)',
                              hintText: 'Ej: 68.5',
                              helperText: _hintFor(
                                ClinicalMetricType.dryWeight,
                              ),
                              prefixIcon: const Icon(
                                PhosphorIconsRegular.scales,
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final n = _parseNum(v);
                              if (n == null || n < 10 || n > 300) {
                                return 'Ingresá un peso válido entre 10 y 300 kg';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _systolicCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'PA Sistólica (mmHg)',
                                    hintText: 'Ej: 130',
                                    helperText: _hintFor(
                                      ClinicalMetricType.bloodPressure,
                                    ),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return null;
                                    }
                                    final n = _parseNum(v);
                                    if (n == null || n < 50 || n > 300) {
                                      return 'Entre 50 y 300';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _diastolicCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'PA Diastólica (mmHg)',
                                    hintText: 'Ej: 80',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return null;
                                    }
                                    final n = _parseNum(v);
                                    if (n == null || n < 30 || n > 200) {
                                      return 'Entre 30 y 200';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _piaCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'PIA (cmH₂O)',
                                    hintText: 'Ej: 12.5',
                                    helperText: _hintFor(ClinicalMetricType.pia),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return null;
                                    }
                                    final n = _parseNum(v);
                                    if (n == null || n < 0 || n > 50) {
                                      return 'Entre 0 y 50';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _targetUfCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        signed: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'Meta UF diaria (ml)',
                                    hintText: 'Ej: -800',
                                    helperText:
                                        _hintFor(
                                          ClinicalMetricType.targetDailyUf,
                                        ) ??
                                        'Negativo en balance (ej. -800)',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return null;
                                    }
                                    final n = _parseNum(v);
                                    if (n == null || n.abs() > 4000) {
                                      return 'Entre -4000 y 0 ml';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Tab 1: Parámetros y Catéter
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Empresa / esquema de bolsas',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<BagBrand>(
                              segments: const [
                                ButtonSegment(
                                  value: BagBrand.nefra,
                                  label: Text('Nefra (1,5 / 2,3 / 4,25%)'),
                                ),
                                ButtonSegment(
                                  value: BagBrand.baxter,
                                  label: Text('Baxter (1,5 / 2,5 / 4,25%)'),
                                ),
                              ],
                              selected: {_bagBrand},
                              onSelectionChanged: (s) =>
                                  setState(() => _bagBrand = s.first),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _ktvCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'Último Kt/V semanal',
                                    hintText: 'Ej: 2.15',
                                    helperText: _hintFor(ClinicalMetricType.ktv),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return null;
                                    }
                                    final n = _parseNum(v);
                                    if (n == null || n < 0.1 || n > 10.0) {
                                      return 'Entre 0.1 y 10.0';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: _DateSelectorField(
                                  label: 'Fecha Kt/V',
                                  valueText: _fmtDate(_ktvDate ?? _controlDate),
                                  onTap: () => _pickDate(
                                    initial: _ktvDate ?? _controlDate,
                                    onSelected: (d) =>
                                        setState(() => _ktvDate = d),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<PetTransportType>(
                                  initialValue: _petType,
                                  decoration: InputDecoration(
                                    labelText: 'Último PET',
                                    helperText: _hintFor(ClinicalMetricType.pet),
                                  ),
                                  items: [
                                    for (final t in PetTransportType.values)
                                      DropdownMenuItem(
                                        value: t,
                                        child: Text(t.label),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _petType = v),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: _DateSelectorField(
                                  label: 'Fecha PET',
                                  valueText: _fmtDate(_petDate ?? _controlDate),
                                  onTap: () => _pickDate(
                                    initial: _petDate ?? _controlDate,
                                    onSelected: (d) =>
                                        setState(() => _petDate = d),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _DateSelectorField(
                            label: 'Colocación de catéter (opcional)',
                            valueText: _fmtDate(_catheterDate),
                            clearable: _catheterDate != null,
                            onClear: () => setState(() => _catheterDate = null),
                            onTap: () => _pickDate(
                              initial: _catheterDate ?? _controlDate,
                              onSelected: (d) =>
                                  setState(() => _catheterDate = d),
                            ),
                          ),
                          if (_catheterDate != null) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _catheterNotesCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Detalle / tipo de catéter',
                                hintText: 'Ej: Tenckhoff doble cuff',
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _DateSelectorField(
                            label: 'Recambio de extensor / set (opcional)',
                            valueText: _fmtDate(_extensorDate),
                            clearable: _extensorDate != null,
                            onClear: () => setState(() => _extensorDate = null),
                            onTap: () => _pickDate(
                              initial: _extensorDate ?? _controlDate,
                              onSelected: (d) =>
                                  setState(() => _extensorDate = d),
                            ),
                          ),
                          if (_extensorDate != null) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _extensorNotesCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Notas del recambio',
                                hintText: 'Ej: Recambio programado semestral',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Tab 2: Eventos Infecciosos
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Registrar nuevo episodio de Peritonitis'),
                            value: _registerPeritonitis,
                            onChanged: (v) =>
                                setState(() => _registerPeritonitis = v),
                          ),
                          if (_registerPeritonitis) ...[
                            _DateSelectorField(
                              label: 'Fecha de episodio de peritonitis',
                              valueText: _fmtDate(_peritonitisDate),
                              onTap: () => _pickDate(
                                initial: _peritonitisDate,
                                onSelected: (d) =>
                                    setState(() => _peritonitisDate = d),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _peritonitisGermCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Germen aislado',
                                hintText: 'Ej: Staphylococcus epidermidis',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _peritonitisNotesCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Sensibilidad y esquema antibiótico',
                                hintText: 'Ej: Sensible a vancomicina / esquema 14 días',
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Registrar nuevo episodio de Tunelitis'),
                            value: _registerTunnelitis,
                            onChanged: (v) =>
                                setState(() => _registerTunnelitis = v),
                          ),
                          if (_registerTunnelitis) ...[
                            _DateSelectorField(
                              label: 'Fecha de tunelitis',
                              valueText: _fmtDate(_tunnelitisDate),
                              onTap: () => _pickDate(
                                initial: _tunnelitisDate,
                                onSelected: (d) =>
                                    setState(() => _tunnelitisDate = d),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _tunnelitisNotesCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Detalle / tratamiento de tunelitis',
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Text(
                            'Episodios infecciosos registrados (${infections.length})',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          if (infections.isEmpty)
                            Text(
                              'Sin episodios previos registrados.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.onSurfaceVariant),
                            )
                          else
                            ...infections.map(
                              (e) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      PhosphorIconsRegular.warningCircle,
                                      size: 16,
                                      color: e.metricType ==
                                              ClinicalMetricType.peritonitis
                                          ? AppColors.error
                                          : AppColors.warning,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${e.metricType.label} · ${e.recordedDate}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            e.formattedValue(),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(PhosphorIconsRegular.floppyDisk),
                      label: Text(_saving ? 'Guardando...' : 'Guardar en ficha'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateSelectorField extends StatelessWidget {
  final String label;
  final String valueText;
  final VoidCallback onTap;
  final bool clearable;
  final VoidCallback? onClear;

  const _DateSelectorField({
    required this.label,
    required this.valueText,
    required this.onTap,
    this.clearable = false,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(PhosphorIconsRegular.calendarBlank),
          suffixIcon: clearable && onClear != null
              ? IconButton(
                  icon: const Icon(PhosphorIconsRegular.x, size: 16),
                  onPressed: onClear,
                )
              : null,
        ),
        child: Text(valueText),
      ),
    );
  }
}

class _BagBrandAndTargetDialog extends StatefulWidget {
  final WidgetRef ref;
  final String patientId;
  final BagBrand currentBrand;
  final int? currentTargetUfMl;

  const _BagBrandAndTargetDialog({
    required this.ref,
    required this.patientId,
    required this.currentBrand,
    required this.currentTargetUfMl,
  });

  @override
  State<_BagBrandAndTargetDialog> createState() =>
      _BagBrandAndTargetDialogState();
}

class _BagBrandAndTargetDialogState extends State<_BagBrandAndTargetDialog> {
  final _formKey = GlobalKey<FormState>();
  late BagBrand _brand;
  late final TextEditingController _targetCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _brand = widget.currentBrand;
    _targetCtrl = TextEditingController(
      text: widget.currentTargetUfMl != null
          ? widget.currentTargetUfMl.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final targetRaw = int.tryParse(_targetCtrl.text.trim());
    final brandChanged = _brand != widget.currentBrand;
    final targetChanged =
        targetRaw != null &&
        (targetRaw > 0 ? -targetRaw : targetRaw) != widget.currentTargetUfMl;

    if (!brandChanged && !targetChanged) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _saving = true);
    try {
      final ctrl = widget.ref.read(patientControllerProvider);
      await ctrl.addClinicalEntries(
        patientId: widget.patientId,
        bagBrand: brandChanged ? _brand : null,
        entries: [
          if (targetChanged)
            ClinicalEntryInput(
              metricType: ClinicalMetricType.targetDailyUf,
              recordedDate: DateUtils.dateOnly(DateTime.now()),
              primaryValue: (targetRaw > 0 ? -targetRaw : targetRaw).toDouble(),
            ),
        ],
      );
      if (mounted) {
        AppSnackBar.success(context, 'Configuración clínica actualizada');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showException(
          context,
          e,
          'No se pudo guardar la configuración.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marca de bolsas y Meta UF'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Esquema de concentraciones',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<BagBrand>(
                  segments: const [
                    ButtonSegment(
                      value: BagBrand.nefra,
                      label: Text('Nefra (2,3%)'),
                    ),
                    ButtonSegment(
                      value: BagBrand.baxter,
                      label: Text('Baxter (2,5%)'),
                    ),
                  ],
                  selected: {_brand},
                  onSelectionChanged: (s) => setState(() => _brand = s.first),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _targetCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Meta UF diaria óptima (ml)',
                  hintText: 'Ej: -800',
                  helperText: 'Opcional. Usado para umbral amarillo del gráfico.',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = int.tryParse(v.trim());
                  if (n == null || n.abs() > 4000) {
                    return 'Ingresá un valor entre -4000 y 0 ml';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
  }
}
