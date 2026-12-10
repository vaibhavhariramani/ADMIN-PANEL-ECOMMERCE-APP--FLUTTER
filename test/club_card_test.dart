import 'package:ecom_admin_panel/data/club_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a club card QR is told apart from a product barcode', () {
    expect(clubCardNumber('ECOM000000000001'), 'ECOM000000000001');
    expect(clubCardNumber(' ecom000000000001\n'), 'ECOM000000000001');
    expect(clubCardNumber('VDS123456789012'), 'VDS123456789012');
    expect(clubCardNumber('8900000000017'), isNull);
    expect(clubCardNumber('ECOM12'), isNull);
  });

  test('a card scanned into the phone box is taken out of it', () {
    final hit = clubCardInside('98765ECOM000000000001');
    expect(hit?.card, 'ECOM000000000001');
    expect(hit?.rest, '98765');
    expect(clubCardInside('9876543210'), isNull);
  });

  test('the customer category picks its own price', () {
    final rice = BillLine(
      productId: 'rice',
      name: 'Rice',
      mrp: 650,
      selling: 560,
      tierPrices: {'gold': 520},
      count: 2,
    );
    expect(billTotal([rice], ''), 1120);
    expect(billTotal([rice], 'gold'), 1040);
    expect(billTotal([rice], 'silver'), 1120);
    expect(pointsFor(billTotal([rice], 'gold')), 1040);
  });

  test('the card reads its category and available points', () {
    final card = ClubCard('ECOM1', {
      'points': 2000,
      'convertedPoints': 1500,
      'tier': 'gold',
    });
    expect(card.tierLabel, 'Gold');
    expect(card.available, 500);
    expect(ClubCard('ECOM2', {'tier': 'vip'}).tierLabel, 'Regular');
  });
}
