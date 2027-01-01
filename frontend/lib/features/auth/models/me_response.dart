import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';
import 'package:frontend_dialysis_record/features/patients/models/patient_clinical_models.dart';

class LinkedDoctorInfo {
  final String id;
  final String name;
  final String surname;

  const LinkedDoctorInfo({
    required this.id,
    required this.name,
    required this.surname,
  });

  String get fullName {
    final joined = '$name $surname'.trim();
    return joined.isEmpty ? 'Médico asociado' : joined;
  }

  factory LinkedDoctorInfo.fromJson(Map<String, dynamic> json) {
    return LinkedDoctorInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      surname: (json['surname'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'name': name, 'surname': surname};
  }
}

class MeResponse {
  final String? id;
  final String? email;
  final String? name;
  final String? surname;
  final String role;
  final String? dni;
  final String? dateOfBirth;
  final String? address;
  final String? number;
  final String? doctorName;
  final String? doctorId;
  final int? patientCount;
  final List<String> patientIds;
  final List<double> customConcentrations;
  final List<LinkedDoctorInfo> linkedDoctors;
  final BagBrand bagBrand;
  final ClinicalPreview? clinicalPreview;

  MeResponse({
    required this.role,
    this.id,
    this.email,
    this.name,
    this.surname,
    this.dni,
    this.dateOfBirth,
    this.address,
    this.number,
    this.doctorName,
    this.doctorId,
    this.patientCount,
    this.patientIds = const [],
    this.customConcentrations = const [],
    this.linkedDoctors = const [],
    this.bagBrand = BagBrand.nefra,
    this.clinicalPreview,
  });

  factory MeResponse.fromJson(Map<String, dynamic> json) {
    final rawPatientIds = json['patientIds'];
    final rawCustomConcentrations = json['customConcentrations'];
    final rawLinkedDoctors = json['linkedDoctors'];
    final rawPreview = json['clinicalPreview'];
    return MeResponse(
      role: (json['role'] ?? '').toString(),
      id: json['id']?.toString(),
      email: json['email']?.toString(),
      name: json['name']?.toString(),
      surname: json['surname']?.toString(),
      dni: json['dni']?.toString(),
      dateOfBirth: json['dateOfBirth']?.toString(),
      address: json['address']?.toString(),
      number: json['number']?.toString(),
      doctorName: json['doctorName']?.toString(),
      doctorId: json['doctorId']?.toString(),
      patientCount: _toInt(json['patientCount']),
      patientIds: rawPatientIds is List
          ? rawPatientIds.map((e) => e.toString()).toList()
          : const [],
      customConcentrations: rawCustomConcentrations is List
          ? rawCustomConcentrations.map(_toDouble).whereType<double>().toList()
          : const [],
      linkedDoctors: rawLinkedDoctors is List
          ? rawLinkedDoctors
                .whereType<Map<String, dynamic>>()
                .map(LinkedDoctorInfo.fromJson)
                .where((d) => d.id.isNotEmpty)
                .toList()
          : const [],
      bagBrand: BagBrand.fromJson(json['bagBrand']),
      clinicalPreview: rawPreview is Map<String, dynamic>
          ? ClinicalPreview.fromJson(rawPreview)
          : null,
    );
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value.toString());
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'surname': surname,
      'role': role,
      'dni': dni,
      'dateOfBirth': dateOfBirth,
      'address': address,
      'number': number,
      'doctorName': doctorName,
      'doctorId': doctorId,
      'patientCount': patientCount,
      'patientIds': patientIds,
      'customConcentrations': customConcentrations,
      'linkedDoctors': linkedDoctors.map((d) => d.toJson()).toList(),
      'bagBrand': bagBrand.apiValue,
      if (clinicalPreview != null) 'clinicalPreview': clinicalPreview!.toJson(),
    };
  }
}
