import 'package:flutter/material.dart';

enum BagBrand {
  nefra,
  baxter;

  String get apiValue => this == BagBrand.baxter ? 'BAXTER' : 'NEFRA';

  String get displayName => this == BagBrand.baxter ? 'Baxter' : 'Nefra';

  double get greenConcentration => this == BagBrand.baxter ? 2.5 : 2.3;

  String get summaryLabel =>
      this == BagBrand.baxter ? '1,5% / 2,5% / 4,25%' : '1,5% / 2,3% / 4,25%';

  static BagBrand fromJson(dynamic raw) {
    final normalized = (raw ?? '').toString().trim().toUpperCase();
    if (normalized == 'BAXTER') return BagBrand.baxter;
    return BagBrand.nefra;
  }
}

class BagConcentrationOption {
  final String label;
  final double value;
  final Color color;

  const BagConcentrationOption({
    required this.label,
    required this.value,
    required this.color,
  });
}

abstract final class BagBrandCatalog {
  static const Color yellowColor = Color(0xFFFFC107);
  static const Color greenColor = Color(0xFF4CAF50);
  static const Color redColor = Color(0xFFD32F2F);
  static const Color icodextrinColor = Color(0xFF9C27B0);

  static List<double> fixedValuesFor(BagBrand brand) => [
    1.5,
    brand.greenConcentration,
    4.25,
  ];

  static List<BagConcentrationOption> optionsFor(BagBrand brand) => [
    const BagConcentrationOption(
      label: 'Amarillo',
      value: 1.5,
      color: yellowColor,
    ),
    BagConcentrationOption(
      label: 'Verde',
      value: brand.greenConcentration,
      color: greenColor,
    ),
    const BagConcentrationOption(
      label: 'Rojo',
      value: 4.25,
      color: redColor,
    ),
  ];

  static bool isFixedForBrand(double value, BagBrand brand) {
    return fixedValuesFor(brand).any((f) => (f - value).abs() < 0.0001);
  }

  /// Colorea de manera consistente tanto esquemas Nefra (2.3%) como Baxter (2.5%),
  /// preservando la lectura de historiales previos tras un cambio de marca.
  static Color? semanticColorForConcentration(double? c) {
    if (c == null) return null;
    if ((c - 1.5).abs() < 0.1) return yellowColor;
    if ((c - 2.3).abs() < 0.1 || (c - 2.5).abs() < 0.1) return greenColor;
    if ((c - 4.25).abs() < 0.1) return redColor;
    if ((c - 7.5).abs() < 0.1) return icodextrinColor;
    return null;
  }
}
