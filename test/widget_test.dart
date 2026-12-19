import 'package:drip/core/format.dart';
import 'package:drip/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stock follows server order: weight → color → product', () {
    final p = Product({
      'id': 'p1',
      'name': 'محصول',
      'price': 15,
      'stock': 5,
      'colors': [
        {'name': 'أسود', 'hex': '#000000', 'stock': 2},
        {'name': 'أبيض', 'hex': '#ffffff', 'stock': 0},
      ],
      'weight_options': [
        {'label': '250غ', 'price': 15, 'stock': 3},
        {'label': '1كغ', 'price': 50},
      ],
    });
    expect(p.effectiveStock('', '250غ'), 3);
    expect(p.effectiveStock('أبيض', '1كغ'), 0);
    expect(p.effectiveStock('أسود', '1كغ'), 2);
    expect(p.effectiveStock(), 3 + 5);
    expect(p.unitPrice('1كغ'), 50);
    expect(p.unitPrice(''), 15);
  });

  test('formatting', () {
    expect(groupDigits(6357), '6,357');
    expect(groupDigits(1234567), '1,234,567');
    expect(fmtUSD(39), '\$39');
    expect(fmtUSD(12.5), '\$12.50');
    expect(normalizeArabic('إبريق  القهوة'), 'ابريق القهوه');
    expect(maskPhone('0949084316'), '094•••316');
  });

  test('safe image urls', () {
    expect(safeImageUrl('https://x.com/a.jpg'), 'https://x.com/a.jpg');
    expect(safeImageUrl('/assets/kit.webp'), 'https://dripsyr.com/assets/kit.webp');
    expect(safeImageUrl('http://x.com/a.jpg'), '');
  });
}
