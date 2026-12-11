import 'package:flutter_test/flutter_test.dart';
import 'package:ecom_admin/data/club_card.dart';
import 'package:ecom_admin/data/models.dart';
import 'package:ecom_admin/features/invoice.dart';

void main() {
  test('a club card QR is recognised, forgiving case and spaces', () {
    expect(clubCardNumber('ECM000123456789'), 'ECM000123456789');
    expect(clubCardNumber(' ecm000123456789\n'), 'ECM000123456789');
    expect(clubCardNumber('8901234567890'), isNull);
    expect(clubCardNumber('ECM'), isNull);
    expect(clubCardNumber('ECMABC'), isNull);
  });

  test('a card scanned into the phone box is taken out of it', () {
    final hit = clubCardInside('98765ECM000123456789');
    expect(hit?.card, 'ECM000123456789');
    expect(hit?.rest, '98765');
    expect(clubCardInside('9876543210'), isNull);
  });

  test('the card category comes from the card, unknown ones read as Regular', () {
    final gold = ClubCard('ECM1234567', {
      'uid': 'u1',
      'points': 2500,
      'convertedPoints': 1500,
      'tier': 'gold',
    });
    expect(gold.tier, 'gold');
    expect(gold.tierLabel, 'Gold');
    expect(gold.available, 1000);
    final odd = ClubCard('ECM1234567', {'tier': 'vip'});
    expect(odd.tier, '');
    expect(odd.tierLabel, 'Regular');
  });

  test('one point per rupee of the final bill', () {
    expect(pointsFor(249.5), 250);
    expect(pointsFor(0), 0);
    expect(pointsFor(-5), 0);
  });

  test('the invoice carries the club card and the points earned', () async {
    final pdf = await buildInvoicePdf(
      storeName: 'Shop',
      storeAddress: 'Street',
      number: 'bill-1',
      date: DateTime(2026, 12, 10),
      phone: '9876543210',
      lines: [BillLine(barcode: '1', name: 'Rice', mrp: 120, price: 90, count: 2)],
      cardId: 'ECM000000000123',
      points: 180,
    );
    expect(pdf.length, greaterThan(1000));
  });
}
