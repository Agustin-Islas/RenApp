/// Formatea una concentración de dextrosa en español (ej. `1.5` -> `1,5`, `4.25` -> `4,25`, `5.0` -> `5`).
String formatConcentrationValue(double value) {
  if ((value - value.roundToDouble()).abs() < 0.001) {
    return value.round().toString();
  }
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0$'), '')
      .replaceAll('.', ',');
}
