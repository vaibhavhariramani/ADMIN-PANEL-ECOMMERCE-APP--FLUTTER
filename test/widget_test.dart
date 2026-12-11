import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecom_admin/core/format.dart';
import 'package:ecom_admin/core/scan_gate.dart';
import 'package:ecom_admin/core/session.dart';
import 'package:ecom_admin/core/widgets.dart';
import 'package:ecom_admin/data/barcode_lookup.dart';
import 'package:ecom_admin/data/day_book.dart';
import 'package:ecom_admin/data/models.dart';
import 'package:ecom_admin/data/offer_math.dart';
import 'package:ecom_admin/data/order_stock.dart';
import 'package:ecom_admin/data/salary.dart';
import 'package:ecom_admin/data/shared_stream.dart';

void main() {
  test('bill totals', () {
    final lines = [
      BillLine(barcode: '1', name: 'Rice', mrp: 100, price: 90, count: 2),
      BillLine(barcode: '', name: 'Bag', mrp: 5, price: 5),
    ];
    expect(billTotal(lines), 185);
    expect(billMrpTotal(lines), 205);
  });

  test('an offer never raises a price', () {
    expect(offerPrice(mrp: 100, selling: 95, percent: 20), 80);
    expect(offerPrice(mrp: 100, selling: 70, percent: 20), 70);
  });

  test('roles come from claims', () {
    expect(roleFromClaims({'admin': true}), Role.superAdmin);
    expect(roleFromClaims({'staff': true}), Role.employee);
    expect(roleFromClaims({'staff': true, 'manager': true}), Role.manager);
    expect(roleFromClaims({'manager': true}), Role.none);
    expect(roleFromClaims(null), Role.none);
  });

  test('legacy walk-in booking values have no date', () {
    expect(bookingDate(2100), isNull);
    expect(bookingDate(DateTime(2026).microsecondsSinceEpoch), DateTime(2026));
  });

  test('shop order units are summed per product', () {
    expect(
      soldUnits([
        {'productID': 'a', 'pieces': 2},
        {'productID': 'a'},
        {'pieces': 4},
      ]),
      {'a': 3},
    );
  });

  test('day book totals cost and flags units with no purchase price', () {
    expect(
      salesSide(
        totals: [100, 50],
        lines: [('a', 2), ('b', 1), ('', 3)],
        costs: {'a': 30, 'b': 0},
      ),
      (bills: 2, sales: 150.0, cost: 60.0, uncosted: 4),
    );
  });

  group('pay', () {
    // Rostered 1-4; worked the 1st, sick on the 2nd and 3rd, 4th still ahead.
    Pay pay(String role, double rate) => computePay(
          role: role,
          rate: rate,
          paidSickAllowance: 1,
          hoursPerDay: 8,
          rostered: {'2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04'},
          shifts: [(day: '2026-12-01', hours: 9, approved: true)],
          sickDays: {'2026-12-02', '2026-12-03'},
          today: '2026-12-04',
        );

    test('monthly staff lose a day for each unpaid absence', () {
      expect(pay('full_time', 4000).amount, 3000);
      expect(pay('full_time', 4000).unpaid, 1);
    });

    test('hourly staff get approved hours and paid sick days', () {
      expect(pay('part_time', 100).amount, 1700);
    });
  });

  test('a barcode held in view counts once', () {
    final gate = ScanGate();
    final t = DateTime(2026);
    DateTime at(int ms) => t.add(Duration(milliseconds: ms));
    expect(gate.accept('1', at(0)), isTrue);
    expect(gate.accept('1', at(1000)), isFalse);
    expect(gate.accept('1', at(2000)), isFalse);
    expect(gate.accept('2', at(2100)), isTrue);
    expect(gate.accept('2', at(4000)), isTrue);
  });

  test('a shared stream hands its last value to a late listener', () async {
    var subscriptions = 0;
    final shared = SharedStream<int>(() {
      subscriptions++;
      return Stream.value(7);
    });
    expect(await shared.stream.first, 7);
    expect(await shared.stream.first, 7);
    expect(subscriptions, 1);
  });

  test('an online product result is read, brand first', () {
    expect(
      parseHint({
        'product': {'product_name': 'Gold Biscuits', 'brands': 'Parle,Other', 'quantity': '100 g'}
      }),
      (name: 'Parle Gold Biscuits', description: '', packSize: '100 g', image: ''),
    );
    expect(parseHint({'status': 0}), isNull);
  });

  test('a customer category price applies only where one is set', () {
    final p = Product('1', {
      'selling': 90,
      'tierPrices': {'gold': '80'}
    });
    expect(p.tierPrice('gold'), 80);
    expect(p.tierPrice('silver'), isNull);
    expect(p.tierPrice(''), isNull);
  });

  testWidgets('BusyButton blocks a second tap and reports failure', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: BusyButton(
          label: 'Go',
          onPressed: () async {
            calls++;
            await Future<void>.delayed(const Duration(milliseconds: 100));
            throw Exception('nope');
          },
        ),
      ),
    ));
    await tester.tap(find.text('Go'));
    await tester.pump();
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(calls, 1);
    expect(find.text('nope'), findsOneWidget);
  });
}
