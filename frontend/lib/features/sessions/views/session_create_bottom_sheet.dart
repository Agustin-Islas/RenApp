import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend_dialysis_record/core/providers/providers.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/core/utils/concentration_formatter.dart';
import 'package:frontend_dialysis_record/features/auth/providers/auth_providers.dart';
import 'package:frontend_dialysis_record/features/sessions/models/session_dto.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

class SessionCreateFormData {
  final DateTime date;
  final TimeOfDay hour;
  final int bag;
  final double concentration;
  final int infusion;
  final int drainage;
  final String? observations;

  SessionCreateFormData({
    required this.date,
    required this.hour,
    required this.bag,
    required this.concentration,
    required this.infusion,
    required this.drainage,
    this.observations,
  });
}

class SessionCreateBottomSheet extends ConsumerStatefulWidget {
  final Future<void> Function(SessionCreateFormData data) onSubmit;
  final DateTime initialDate;
  final SessionDto? initialSession;
  final List<double> customConcentrations;
  final List<SessionDto> existingSessions;
  final BagBrand bagBrand;

  const SessionCreateBottomSheet({
    super.key,
    required this.onSubmit,
    required this.initialDate,
    this.initialSession,
    this.customConcentrations = const [],
    this.existingSessions = const [],
    this.bagBrand = BagBrand.nefra,
  });

  @override
  ConsumerState<SessionCreateBottomSheet> createState() =>
      _SessionCreateBottomSheetState();
}

class _SessionCreateBottomSheetState
    extends ConsumerState<SessionCreateBottomSheet>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();

  late DateTime _date;
  late TimeOfDay _time;

  final _bagCtrl = TextEditingController();
  final _infusionCtrl = TextEditingController();
  final _drainageCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  final _infusionFocusNode = FocusNode();
  final _drainageFocusNode = FocusNode();
  final _obsFocusNode = FocusNode();
  FocusNode? _lastFocusedNode;

  double? _selectedConcentration = 1.5;
  bool _loading = false;

  bool get _isEditing => widget.initialSession != null;

  bool _isSameDay(String? dateStr, DateTime target) {
    if (dateStr == null || dateStr.isEmpty) return false;
    final isoStr = DateUtils.dateOnly(
      target,
    ).toIso8601String().substring(0, 10);
    if (dateStr.startsWith(isoStr)) return true;
    final parsed = DateTime.tryParse(dateStr);
    if (parsed != null) {
      return parsed.year == target.year &&
          parsed.month == target.month &&
          parsed.day == target.day;
    }
    final dayStr = target.day.toString().padLeft(2, '0');
    final monthStr = target.month.toString().padLeft(2, '0');
    final yearStr = target.year.toString();
    if (dateStr.startsWith('$dayStr/$monthStr/$yearStr') ||
        dateStr.startsWith('$dayStr-$monthStr-$yearStr')) {
      return true;
    }
    return false;
  }

  static const int _clinicalCutoffHour = 2;

  DateTime _computeRealCalendarDate(DateTime selectedClinicalDate, TimeOfDay selectedTime) {
    if (selectedTime.hour >= 0 && selectedTime.hour < _clinicalCutoffHour) {
      return DateTime(
        selectedClinicalDate.year,
        selectedClinicalDate.month,
        selectedClinicalDate.day + 1,
        selectedTime.hour,
        selectedTime.minute,
      );
    } else {
      return DateTime(
        selectedClinicalDate.year,
        selectedClinicalDate.month,
        selectedClinicalDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    }
  }

  int _calculateSuggestedBag() {
    int count = 0;
    for (final s in widget.existingSessions) {
      if (_isSameDay(s.effectiveDate ?? s.date, _date)) {
        count++;
      }
    }
    return count + 1;
  }

  Future<void> _fetchSuggestedBag() async {
    if (_isEditing) return;
    try {
      final me = ref.read(authStateProvider).valueOrNull;
      final patientId = me?.id;
      if (patientId == null) return;
      final patientCtrl = ref.read(patientControllerProvider);
      final sessions = await patientCtrl.getSessionsByDay(
        patientId: patientId,
        day: _date,
      );
      if (mounted && !_isEditing) {
        setState(() {
          _bagCtrl.text = (sessions.length + 1).toString();
        });
      }
    } catch (_) {
      // Ignorar fallo de red y mantener valor local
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final session = widget.initialSession;
    _time = _parseTime(session?.hour) ?? TimeOfDay.now();
    
    if (session != null) {
      _date = _parseDate(session.effectiveDate) ?? widget.initialDate;
    } else {
      _date = widget.initialDate;
      if (_time.hour < _clinicalCutoffHour) {
         final now = DateTime.now();
         if (_date.year == now.year && _date.month == now.month && _date.day == now.day) {
            _date = DateUtils.dateOnly(_date.subtract(const Duration(days: 1)));
         }
      }
    }
    if (session != null && session.bag != null) {
      _bagCtrl.text = session.bag!.toString();
    } else {
      _bagCtrl.text = _calculateSuggestedBag().toString();
      _fetchSuggestedBag();
    }
    _infusionCtrl.text = session?.infusion?.toString() ?? '';
    _drainageCtrl.text = session?.drainage?.toString() ?? '';
    _obsCtrl.text = session?.observations ?? '';
    _selectedConcentration = session?.concentration;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _infusionFocusNode.dispose();
    _drainageFocusNode.dispose();
    _obsFocusNode.dispose();
    _bagCtrl.dispose();
    _infusionCtrl.dispose();
    _drainageCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_infusionFocusNode.hasFocus) {
        _lastFocusedNode = _infusionFocusNode;
      } else if (_drainageFocusNode.hasFocus) {
        _lastFocusedNode = _drainageFocusNode;
      } else if (_obsFocusNode.hasFocus) {
        _lastFocusedNode = _obsFocusNode;
      }
    } else if (state == AppLifecycleState.resumed) {
      final node = _lastFocusedNode;
      if (node != null && mounted) {
        // Breve retardo para permitir que la ventana nativa (Android/iOS) reconecte el IME
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted && node.canRequestFocus) {
            node.requestFocus();
          }
        });
      }
    }
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  int? _parseInt(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    final v = int.tryParse(t);
    if (v == null || v < 0) return null;
    return v;
  }

  String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$day/$m/$y';
  }

  Future<void> _pickDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('es', 'ES'),
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );

    if (picked != null) {
      setState(() {
        _date = DateUtils.dateOnly(picked);
        if (!_isEditing) {
          _bagCtrl.text = _calculateSuggestedBag().toString();
        }
      });
      if (!_isEditing) {
        _fetchSuggestedBag();
      }
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _time = picked;
        if (!_isEditing) {
          _bagCtrl.text = _calculateSuggestedBag().toString();
        }
      });
      if (!_isEditing) {
        _fetchSuggestedBag();
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedConcentration == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una concentración')),
      );
      return;
    }

    final realDate = _computeRealCalendarDate(_date, _time);
    final data = SessionCreateFormData(
      date: realDate,
      hour: _time,
      bag: _parseInt(_bagCtrl.text)!,
      concentration: _selectedConcentration!,
      infusion: _parseInt(_infusionCtrl.text)!,
      drainage: _parseInt(_drainageCtrl.text)!,
      observations: _obsCtrl.text.trim().isEmpty ? null : _obsCtrl.text.trim(),
    );

    setState(() => _loading = true);
    try {
      await widget.onSubmit(data);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validateVolume(String? value, String label, int max) {
    if (value == null || value.trim().isEmpty) return '$label requerido';
    final parsed = _parseInt(value);
    if (parsed == null) return 'Número inválido';
    if (parsed < 0) return '$label no puede ser negativo';
    if (parsed > max) return '$label máx: $max ml';
    return null;
  }

  List<_ConcentrationOption> _concentrationOptions() {
    final options = BagBrandCatalog.optionsFor(widget.bagBrand)
        .map((o) => _ConcentrationOption(label: o.label, value: o.value))
        .toList();
    final custom = [...widget.customConcentrations]..sort();
    for (final value in custom) {
      if (!options.any((option) => _same(option.value, value))) {
        options.add(_ConcentrationOption(label: 'Personalizada', value: value));
      }
    }
    final selected = _selectedConcentration;
    if (selected != null &&
        !options.any((option) => _same(option.value, selected))) {
      options.add(_ConcentrationOption(label: 'Actual', value: selected));
    }
    return options;
  }

  bool _same(double a, double b) => (a - b).abs() < 0.0001;

  String _formatConcentration(double value) => formatConcentrationValue(value);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _isEditing ? 'Editar cambio' : 'Nuevo cambio',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Cambio N° ${_bagCtrl.text.isEmpty ? "-" : _bagCtrl.text}',
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Date and Time Row
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _loading ? null : _pickDate,
                        borderRadius: BorderRadius.circular(8),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Jornada Clínica',
                            prefixIcon: Icon(PhosphorIconsRegular.calendarBlank, size: 20),
                          ),
                          child: Text(_formatDate(_date), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _loading ? null : _pickTime,
                        borderRadius: BorderRadius.circular(8),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Hora',
                            prefixIcon: Icon(PhosphorIconsRegular.clock, size: 20),
                          ),
                          child: Text(
                            '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Concentration
                Text(
                  'Concentración',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _concentrationOptions().map((option) {
                    final isSelected = _same(_selectedConcentration ?? -1.0, option.value);
                    return ChoiceChip(
                      label: Text('${option.label} (${_formatConcentration(option.value)}%)'),
                      labelStyle: TextStyle(
                        color: isSelected ? scheme.onPrimary : scheme.onSurface,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                      selectedColor: scheme.primary,
                      backgroundColor: scheme.surface,
                      side: BorderSide(
                        color: isSelected ? scheme.primary : scheme.outlineVariant,
                      ),
                      showCheckmark: false,
                      selected: isSelected,
                      onSelected: _loading ? null : (selected) {
                        if (selected) {
                          setState(() => _selectedConcentration = option.value);
                        }
                      },
                    );
                  }).toList(),
                ),
                if (_selectedConcentration == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      'Requerido',
                      style: TextStyle(color: scheme.error, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 20),

                // Fluids
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _infusionCtrl,
                        focusNode: _infusionFocusNode,
                        enabled: !_loading,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'Infusión (ml)',
                          prefixIcon: Icon(PhosphorIconsRegular.drop, size: 20),
                        ),
                        validator: (v) => _validateVolume(v, 'Infusión', 5000),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _drainageCtrl,
                        focusNode: _drainageFocusNode,
                        enabled: !_loading,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'Drenaje (ml)',
                          prefixIcon: Icon(PhosphorIconsRegular.dropHalfBottom, size: 20),
                        ),
                        validator: (v) => _validateVolume(v, 'Drenaje', 5000),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Observations
                TextFormField(
                  controller: _obsCtrl,
                  focusNode: _obsFocusNode,
                  enabled: !_loading,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Observaciones'),
                  validator: (v) => (v ?? '').length > 500 ? 'Máximo 500 caracteres' : null,
                ),
                if (_time.hour < _clinicalCutoffHour) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.amber.shade700,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.nightlight_round,
                          color: Colors.amber.shade800,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Recambio nocturno asociado a la jornada clínica del ${_formatDate(_date)}.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.amber.shade900,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => _showNightShiftHelpDialog(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(6.0),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              PhosphorIconsRegular.question,
                              color: Colors.amber.shade900,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _submit,
                    icon: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      _loading
                          ? 'Guardando...'
                          : (_isEditing ? 'Guardar cambios' : 'Crear cambio'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showNightShiftHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.nightlight_round, color: Colors.amber.shade800),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Recambios Nocturnos',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Text(
            'Su médico necesita ver todos los recambios que usted realiza en su día antes de ir a dormir como un solo "bloque" (su Jornada Clínica).\n\n'
            'Si usted realiza su último recambio a la madrugada (por ejemplo, a las 01:30 AM, antes del corte de las 02:00 AM), el sistema sabrá automáticamente que pertenece a su día anterior y lo guardará ordenado junto con el resto de los cambios de ese día.\n\n'
            'Usted solo asegúrese de seleccionar el día que siente que está cerrando e ingresar la hora real del reloj. Nosotros nos encargamos del resto.',
            style: TextStyle(
              fontSize: 14, 
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _ConcentrationOption {
  final String label;
  final double value;

  const _ConcentrationOption({required this.label, required this.value});
}
