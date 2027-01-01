import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';

enum ClinicalMetricType {
  dryWeight('DRY_WEIGHT', 'Peso seco'),
  bloodPressure('BLOOD_PRESSURE', 'Presión Arterial'),
  pia('PIA', 'Presión Intraabdominal (PIA)'),
  ktv('KTV', 'Último Kt/V'),
  pet('PET', 'Último PET'),
  catheterPlacement('CATHETER_PLACEMENT', 'Colocación de catéter'),
  extensorChange('EXTENSOR_CHANGE', 'Recambio de extensor'),
  tunnelitis('TUNNELITIS', 'Tunelitis'),
  peritonitis('PERITONITIS', 'Peritonitis'),
  targetDailyUf('TARGET_DAILY_UF', 'Meta UF diaria');

  final String apiValue;
  final String label;

  const ClinicalMetricType(this.apiValue, this.label);

  static ClinicalMetricType? fromApi(dynamic raw) {
    final v = (raw ?? '').toString().trim().toUpperCase();
    for (final t in ClinicalMetricType.values) {
      if (t.apiValue == v) return t;
    }
    return null;
  }
}

enum PetTransportType {
  high('HIGH', 'Alto'),
  highAverage('HIGH_AVERAGE', 'Promedio-Alto'),
  lowAverage('LOW_AVERAGE', 'Promedio-Bajo'),
  low('LOW', 'Bajo');

  final String apiValue;
  final String label;

  const PetTransportType(this.apiValue, this.label);

  static PetTransportType? fromApi(dynamic raw) {
    final v = (raw ?? '').toString().trim().toUpperCase();
    for (final t in PetTransportType.values) {
      if (t.apiValue == v) return t;
    }
    return null;
  }
}

class ClinicalPreview {
  final double? dryWeightKg;
  final String? dryWeightDate;
  final int? systolicBp;
  final int? diastolicBp;
  final String? bpDate;
  final int? targetDailyUfMl;
  final double? lastKtvValue;
  final PetTransportType? lastPetTransportType;

  const ClinicalPreview({
    this.dryWeightKg,
    this.dryWeightDate,
    this.systolicBp,
    this.diastolicBp,
    this.bpDate,
    this.targetDailyUfMl,
    this.lastKtvValue,
    this.lastPetTransportType,
  });

  factory ClinicalPreview.fromJson(Map<String, dynamic> json) {
    double? toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    int? toInt(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    return ClinicalPreview(
      dryWeightKg: toDouble(json['dryWeightKg']),
      dryWeightDate: json['dryWeightDate']?.toString(),
      systolicBp: toInt(json['systolicBp']),
      diastolicBp: toInt(json['diastolicBp']),
      bpDate: json['bpDate']?.toString(),
      targetDailyUfMl: toInt(json['targetDailyUfMl']),
      lastKtvValue: toDouble(json['lastKtvValue']),
      lastPetTransportType: PetTransportType.fromApi(
        json['lastPetTransportType'],
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'dryWeightKg': dryWeightKg,
    'dryWeightDate': dryWeightDate,
    'systolicBp': systolicBp,
    'diastolicBp': diastolicBp,
    'bpDate': bpDate,
    'targetDailyUfMl': targetDailyUfMl,
    'lastKtvValue': lastKtvValue,
    'lastPetTransportType': lastPetTransportType?.apiValue,
  };
}

class PatientClinicalEntry {
  final String id;
  final ClinicalMetricType metricType;
  final String recordedDate;
  final double? primaryValue;
  final double? secondaryValue;
  final String? categoryValue;
  final String? textValue;
  final String? recordedByDoctorId;
  final String? recordedByName;
  final String? createdAt;

  const PatientClinicalEntry({
    required this.id,
    required this.metricType,
    required this.recordedDate,
    this.primaryValue,
    this.secondaryValue,
    this.categoryValue,
    this.textValue,
    this.recordedByDoctorId,
    this.recordedByName,
    this.createdAt,
  });

  factory PatientClinicalEntry.fromJson(Map<String, dynamic> json) {
    double? toDouble(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    return PatientClinicalEntry(
      id: (json['id'] ?? '').toString(),
      metricType:
          ClinicalMetricType.fromApi(json['metricType']) ??
          ClinicalMetricType.dryWeight,
      recordedDate: (json['recordedDate'] ?? '').toString(),
      primaryValue: toDouble(json['primaryValue']),
      secondaryValue: toDouble(json['secondaryValue']),
      categoryValue: json['categoryValue']?.toString(),
      textValue: json['textValue']?.toString(),
      recordedByDoctorId: json['recordedByDoctorId']?.toString(),
      recordedByName: json['recordedByName']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }

  String formattedValue() {
    String fmtNum(double? v, {int decimals = 1}) {
      if (v == null) return '--';
      final s = v.toStringAsFixed(decimals).replaceAll('.', ',');
      return s.endsWith(',0') ? s.substring(0, s.length - 2) : s;
    }

    switch (metricType) {
      case ClinicalMetricType.dryWeight:
        return '${fmtNum(primaryValue)} kg';
      case ClinicalMetricType.bloodPressure:
        if (primaryValue == null || secondaryValue == null) return '--';
        return '${primaryValue!.round()}/${secondaryValue!.round()} mmHg';
      case ClinicalMetricType.pia:
        return '${fmtNum(primaryValue)} cmH₂O';
      case ClinicalMetricType.ktv:
        return fmtNum(primaryValue, decimals: 2);
      case ClinicalMetricType.pet:
        return PetTransportType.fromApi(categoryValue)?.label ??
            (categoryValue ?? '--');
      case ClinicalMetricType.targetDailyUf:
        return primaryValue == null ? '--' : '${primaryValue!.round()} ml/d';
      case ClinicalMetricType.catheterPlacement:
      case ClinicalMetricType.extensorChange:
      case ClinicalMetricType.tunnelitis:
        return textValue != null && textValue!.isNotEmpty
            ? textValue!
            : recordedDate;
      case ClinicalMetricType.peritonitis:
        final parts = [
          if (categoryValue != null && categoryValue!.isNotEmpty)
            categoryValue!,
          if (textValue != null && textValue!.isNotEmpty) textValue!,
        ];
        return parts.isEmpty ? 'Registrada' : parts.join(' · ');
    }
  }
}

class PatientClinicalSummary {
  final String patientId;
  final int? ageYears;
  final BagBrand bagBrand;
  final String? asOfDate;
  final Map<ClinicalMetricType, PatientClinicalEntry> snapshot;
  final List<PatientClinicalEntry> history;

  const PatientClinicalSummary({
    required this.patientId,
    this.ageYears,
    required this.bagBrand,
    this.asOfDate,
    this.snapshot = const {},
    this.history = const [],
  });

  factory PatientClinicalSummary.fromJson(Map<String, dynamic> json) {
    final rawSnapshot = json['snapshot'];
    final snapshot = <ClinicalMetricType, PatientClinicalEntry>{};
    if (rawSnapshot is Map<String, dynamic>) {
      for (final entry in rawSnapshot.entries) {
        final metric = ClinicalMetricType.fromApi(entry.key);
        if (metric != null && entry.value is Map<String, dynamic>) {
          snapshot[metric] = PatientClinicalEntry.fromJson(
            entry.value as Map<String, dynamic>,
          );
        }
      }
    }

    final rawHistory = json['history'];
    final history = rawHistory is List
        ? rawHistory
              .whereType<Map<String, dynamic>>()
              .map(PatientClinicalEntry.fromJson)
              .toList()
        : const <PatientClinicalEntry>[];

    final rawAge = json['ageYears'];
    return PatientClinicalSummary(
      patientId: (json['patientId'] ?? '').toString(),
      ageYears: rawAge is num
          ? rawAge.toInt()
          : int.tryParse(rawAge?.toString() ?? ''),
      bagBrand: BagBrand.fromJson(json['bagBrand']),
      asOfDate: json['asOfDate']?.toString(),
      snapshot: snapshot,
      history: history,
    );
  }

  List<PatientClinicalEntry> entriesFor(ClinicalMetricType type) =>
      history.where((e) => e.metricType == type).toList();
}

class ClinicalEntryInput {
  final ClinicalMetricType metricType;
  final DateTime recordedDate;
  final double? primaryValue;
  final double? secondaryValue;
  final String? categoryValue;
  final String? textValue;

  const ClinicalEntryInput({
    required this.metricType,
    required this.recordedDate,
    this.primaryValue,
    this.secondaryValue,
    this.categoryValue,
    this.textValue,
  });

  Map<String, dynamic> toJson() {
    final y = recordedDate.year.toString().padLeft(4, '0');
    final m = recordedDate.month.toString().padLeft(2, '0');
    final d = recordedDate.day.toString().padLeft(2, '0');
    return {
      'metricType': metricType.apiValue,
      'recordedDate': '$y-$m-$d',
      if (primaryValue != null) 'primaryValue': primaryValue,
      if (secondaryValue != null) 'secondaryValue': secondaryValue,
      if (categoryValue != null && categoryValue!.trim().isNotEmpty)
        'categoryValue': categoryValue!.trim(),
      if (textValue != null && textValue!.trim().isNotEmpty)
        'textValue': textValue!.trim(),
    };
  }
}
