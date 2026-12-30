// دوال التنسيق: الأرقام (0-9 إنجليزية)، العملة، التواريخ، والأسماء.

const List<String> kMonthNames = <String>[
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];

/// أيام الأسبوع بدءاً من السبت.
const List<String> kWeekdayShort = <String>[
  'سبت',
  'أحد',
  'اثنين',
  'ثلاثاء',
  'أربعاء',
  'خميس',
  'جمعة',
];

class AppCurrency {
  AppCurrency._();

  static const String syp = 'SYP';
  static const String usd = 'USD';
  static const List<String> all = <String>[syp, usd];

  static String symbol(String code) => code == usd ? '\$' : 'ل.س';

  static String label(String code) => code == usd ? 'دولار' : 'ليرة سورية';
}

/// يحوّل الأرقام العربية/الفارسية إلى 0-9 ويوحّد الفواصل.
String normalizeDigits(String input) {
  final StringBuffer b = StringBuffer();
  for (final int r in input.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(r - 0x0660 + 48);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(r - 0x06F0 + 48);
    } else if (r == 0x066B) {
      b.write('.');
    } else if (r == 0x066C) {
      b.write(',');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// يضيف فواصل الآلاف إلى سلسلة أرقام صحيحة (1500000 -> 1,500,000).
String groupThousands(String digits) {
  final StringBuffer b = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      b.write(',');
    }
    b.write(digits[i]);
  }
  return b.toString();
}

/// رقم بفواصل آلاف وحتى خانتين عشريتين (بدون أصفار زائدة).
String formatNumber(double value) {
  final bool negative = value < 0;
  final String fixed = value.abs().toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  String frac = parts[1];
  while (frac.endsWith('0')) {
    frac = frac.substring(0, frac.length - 1);
  }
  final String intPart = groupThousands(parts[0]);
  final String sign = negative ? '-' : '';
  return frac.isEmpty ? '$sign$intPart' : '$sign$intPart.$frac';
}

String formatMoney(double value, String currency) {
  return '${formatNumber(value)} ${AppCurrency.symbol(currency)}';
}

/// يقرأ المبلغ من نص الحقل (يتجاهل الفواصل).
double? parseAmount(String text) {
  final String cleaned = normalizeDigits(text).replaceAll(',', '').trim();
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

/// يضيف مبلغاً إلى مجاميع حسب العملة.
void addAmount(Map<String, double> totals, String currency, double amount) {
  totals[currency] = (totals[currency] ?? 0) + amount;
}

/// أسطر المجاميع: سطر لكل عملة موجودة، أو صفر بعملة افتراضية إذا لا يوجد شيء.
List<String> moneyLines(Map<String, double> totals, String fallbackCurrency) {
  final List<String> lines = <String>[];
  for (final String c in AppCurrency.all) {
    final double? v = totals[c];
    if (v != null && v != 0) {
      lines.add(formatMoney(v, c));
    }
  }
  if (lines.isEmpty) {
    lines.add(formatMoney(0, fallbackCurrency));
  }
  return lines;
}

String two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

/// الوقت بنظام 12 ساعة (ص/م).
String formatTime(DateTime d) {
  final int h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final String suffix = d.hour < 12 ? 'ص' : 'م';
  return '${two(h12)}:${two(d.minute)} $suffix';
}

String formatDateTime(DateTime d) => '${formatDate(d)}  ${formatTime(d)}';

String monthTitle(DateTime d) => '${kMonthNames[d.month - 1]} ${d.year}';

/// ينظّف الاسم: يزيل المسافات الزائدة.
String cleanName(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

/// صيغة موحدة للمقارنة والبحث (أ/إ/آ = ا ، ة = ه ، ى = ي ، بدون تشكيل).
String normalizeName(String s) {
  String t = cleanName(s).toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  t = t.replaceAll('أ', 'ا');
  t = t.replaceAll('إ', 'ا');
  t = t.replaceAll('آ', 'ا');
  t = t.replaceAll('ٱ', 'ا');
  t = t.replaceAll('ى', 'ي');
  t = t.replaceAll('ة', 'ه');
  return t;
}

/// اسم يوم الأسبوع للتاريخ (DateTime.weekday: الاثنين=1 ... الأحد=7).
String kWeekdayName(DateTime d) {
  const List<String> names = <String>['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  return names[d.weekday - 1];
}

/// بداية اليوم (منتصف الليل).
DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

/// عنوان يوم في السجل: «اليوم»، «مبارح»، أو «الأحد 28 كانون الأول».
String dayTitle(DateTime d, {DateTime? now}) {
  final DateTime today = dayStart(now ?? DateTime.now());
  final DateTime day = dayStart(d);
  final int diff = today.difference(day).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'مبارح';
  final String base = '${kWeekdayName(d)} ${d.day} ${kMonthNames[d.month - 1]}';
  return d.year == today.year ? base : '$base ${d.year}';
}

/// كمية بدون كسور زائدة: 1,200
String formatQty(double q) => formatNumber(q);

/// المبلغ مع العملة بدون إشارة سالبة.
String formatMoneyAbs(double value, String currency) => formatMoney(value.abs(), currency);

/// يجمع خريطتين من المجاميع حسب العملة.
Map<String, double> sumMaps(Map<String, double> a, Map<String, double> b) {
  final Map<String, double> r = Map<String, double>.from(a);
  b.forEach((String c, double v) => r[c] = (r[c] ?? 0) + v);
  return r;
}

/// يطرح خريطة من خريطة حسب العملة.
Map<String, double> subtractMaps(Map<String, double> a, Map<String, double> b) {
  final Map<String, double> r = Map<String, double>.from(a);
  b.forEach((String c, double v) => r[c] = (r[c] ?? 0) - v);
  return r;
}

/// هل كل القيم صفر تقريباً؟
bool isZeroMap(Map<String, double> m) => m.values.every((double v) => v.abs() < 0.005);
