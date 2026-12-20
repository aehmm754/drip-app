import 'package:flutter/services.dart';

import 'format.dart';

/// يضيف فواصل الآلاف تلقائياً أثناء الكتابة (1500000 -> 1,500,000)،
/// ويقبل خانتين عشريتين كحد أقصى، ويحوّل الأرقام العربية إلى 0-9.
class ThousandsInputFormatter extends TextInputFormatter {
  const ThousandsInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String s = normalizeDigits(newValue.text);
    int cursor = newValue.selection.end;
    if (cursor < 0 || cursor > s.length) {
      cursor = s.length;
    }

    final StringBuffer intBuf = StringBuffer();
    final StringBuffer fracBuf = StringBuffer();
    bool hasDot = false;
    int sigBefore = 0; // عدد الخانات المعنوية (أرقام ونقطة) قبل المؤشر

    for (int i = 0; i < s.length; i++) {
      final int code = s.codeUnitAt(i);
      final bool isDigit = code >= 48 && code <= 57;
      if (isDigit) {
        if (hasDot) {
          if (fracBuf.length < 2) {
            fracBuf.write(s[i]);
            if (i < cursor) sigBefore++;
          }
        } else {
          intBuf.write(s[i]);
          if (i < cursor) sigBefore++;
        }
      } else if (s[i] == '.' && !hasDot) {
        hasDot = true;
        if (i < cursor) sigBefore++;
      }
    }

    String intPart = intBuf.toString();

    // إزالة الأصفار الزائدة من اليسار (مع إبقاء صفر واحد)
    int strip = 0;
    while (strip < intPart.length - 1 && intPart[strip] == '0') {
      strip++;
    }
    if (strip > 0) {
      intPart = intPart.substring(strip);
      sigBefore = sigBefore > strip ? sigBefore - strip : 0;
    }

    if (intPart.isEmpty && !hasDot) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    if (intPart.isEmpty && hasDot) {
      intPart = '0';
      if (sigBefore > 0) sigBefore++;
    }

    final String text =
        hasDot ? '${groupThousands(intPart)}.${fracBuf.toString()}' : groupThousands(intPart);

    int pos = 0;
    int count = 0;
    while (pos < text.length && count < sigBefore) {
      if (text[pos] != ',') count++;
      pos++;
    }

    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: pos),
    );
  }
}
