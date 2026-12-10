import 'package:ecom_admin_panel/data/data_provider.dart';
import 'package:ecom_admin_panel/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('asNum reads numbers and numeric strings', () {
    expect(asNum(12), 12);
    expect(asNum('7.5'), 7.5);
    expect(asNum('abc'), 0);
    expect(asNum(null), 0);
  });

  test('asStringList wraps single values and drops empties', () {
    expect(asStringList('560001'), ['560001']);
    expect(asStringList(['a', null, '', 'b']), ['a', 'b']);
    expect(asStringList(null), isEmpty);
  });

  test('searchKeywords builds word prefixes', () {
    final keys = DataProvider.searchKeywords('Red Apple');
    expect(keys, containsAll(['r', 're', 'red', 'a', 'apple']));
    expect(keys.toSet().length, keys.length);
  });
}
