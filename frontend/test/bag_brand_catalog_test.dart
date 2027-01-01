import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_dialysis_record/core/utils/bag_brand_catalog.dart';

void main() {
  test('BagBrandCatalog exposes Nefra (2.3%) and Baxter (2.5%) preserving shared colors', () {
    expect(BagBrand.fromJson(null), BagBrand.nefra);
    expect(BagBrand.fromJson('BAXTER'), BagBrand.baxter);

    expect(BagBrandCatalog.fixedValuesFor(BagBrand.nefra), [1.5, 2.3, 4.25]);
    expect(BagBrandCatalog.fixedValuesFor(BagBrand.baxter), [1.5, 2.5, 4.25]);

    expect(
      BagBrandCatalog.semanticColorForConcentration(2.3),
      BagBrandCatalog.greenColor,
    );
    expect(
      BagBrandCatalog.semanticColorForConcentration(2.5),
      BagBrandCatalog.greenColor,
    );
    expect(
      BagBrandCatalog.semanticColorForConcentration(4.25),
      BagBrandCatalog.redColor,
    );
  });
}
