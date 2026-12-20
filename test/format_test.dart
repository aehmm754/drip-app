import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makbas_alsahn/utils/format.dart';
import 'package:makbas_alsahn/utils/number_input_formatter.dart';

void main() {
  test('formatNumber يضيف فواصل الآلاف', () {
    expect(formatNumber(1500000), '1,500,000');
    expect(formatNumber(1234.5), '1,234.5');
    expect(formatNumber(0), '0');
  });

  test('normalizeName يوحّد الألف والتاء المربوطة والياء', () {
    expect(normalizeName('أحمد'), normalizeName('احمد'));
    expect(normalizeName('فاطمة'), normalizeName('فاطمه'));
    expect(normalizeName('مصطفى'), normalizeName('مصطفي'));
  });

  test('normalizeDigits يحوّل الأرقام العربية إلى 0-9', () {
    expect(normalizeDigits('١٢٣٤'), '1234');
  });

  test('ThousandsInputFormatter يجمّع الأرقام أثناء الكتابة', () {
    const ThousandsInputFormatter f = ThousandsInputFormatter();
    final TextEditingValue r = f.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '1234567',
        selection: TextSelection.collapsed(offset: 7),
      ),
    );
    expect(r.text, '1,234,567');
    expect(r.selection.baseOffset, 9);
  });

  test('formatTime بنظام 12 ساعة (ص/م)', () {
    expect(formatTime(DateTime(2026, 12, 20, 20, 3)), '08:03 م');
    expect(formatTime(DateTime(2026, 12, 20, 0, 5)), '12:05 ص');
  });

  test('moneyLines تعرض كل عملة في سطر', () {
    expect(
      moneyLines(<String, double>{'SYP': 1500000, 'USD': 250}, 'SYP'),
      <String>['1,500,000 ل.س', '250 \$'],
    );
    expect(moneyLines(<String, double>{}, 'USD'), <String>['0 \$']);
  });
}
