import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/core/utils/concentration_formatter.dart';

void main() {
  test('Formats fixed and custom concentrations preserving 4,25%', () {
    expect(formatConcentrationValue(1.5), '1,5');
    expect(formatConcentrationValue(2.3), '2,3');
    expect(formatConcentrationValue(4.25), '4,25');
    expect(formatConcentrationValue(5.0), '5');
  });
}
