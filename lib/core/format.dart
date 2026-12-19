String groupDigits(int n) {
  final neg = n < 0;
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return (neg ? '-' : '') + b.toString();
}

String fmtUSD(num v) {
  final n = v.toDouble();
  if (n == n.roundToDouble()) return '\$${n.toInt()}';
  return '\$${n.toStringAsFixed(2)}';
}

String normalizeArabic(String s) {
  return s
      .toLowerCase()
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp('[إأآا]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String maskPhone(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  return d.length >= 6 ? '${d.substring(0, 3)}•••${d.substring(d.length - 3)}' : '';
}

const _arMonths = ['كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران', 'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول'];

String fmtDateTimeAr(dynamic v) {
  DateTime? d;
  if (v is num) {
    d = DateTime.fromMillisecondsSinceEpoch((v * 1000).toInt());
  } else if (v != null) {
    d = DateTime.tryParse(v.toString());
  }
  if (d == null) return '';
  d = d.toLocal();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ampm = d.hour < 12 ? 'ص' : 'م';
  return '${d.day} ${_arMonths[d.month - 1]}، $h:${d.minute.toString().padLeft(2, '0')} $ampm';
}
