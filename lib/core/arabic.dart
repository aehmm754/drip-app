import 'format.dart';

/// توحيد النص العربي للبحث وفهم الجمل:
/// - الأرقام العربية → 0-9
/// - حذف التشكيل والتطويل
/// - أ/إ/آ/ٱ → ا ، ة → ه ، ى → ي ، ئ → ي ، ؤ → و ، حذف ء
String arNorm(String input) {
  String t = normalizeDigits(input).toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  const Map<String, String> map = <String, String>{
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
    'ئ': 'ي',
    'ؤ': 'و',
    'ء': '',
    'گ': 'ك',
    'ک': 'ك',
    'ی': 'ي',
  };
  final StringBuffer b = StringBuffer();
  for (final String ch in t.split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// هل يحتوي النص [text] (بعد التوحيد) على [query] (بعد التوحيد)؟
bool arContains(String text, String query) {
  final String q = arNorm(query);
  if (q.isEmpty) return true;
  return arNorm(text).contains(q);
}

/// مسافة التعديل (Levenshtein) بين نصين قصيرين.
int editDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  List<int> prev = List<int>.generate(b.length + 1, (int i) => i);
  for (int i = 1; i <= a.length; i++) {
    final List<int> cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (int j = 1; j <= b.length; j++) {
      final int cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final int del = prev[j] + 1;
      final int ins = cur[j - 1] + 1;
      final int sub = prev[j - 1] + cost;
      int m = del < ins ? del : ins;
      if (sub < m) m = sub;
      cur[j] = m;
    }
    prev = cur;
  }
  return prev[b.length];
}

/// تشابه بين 0 و 1.
double similarity(String a, String b) {
  final int longest = a.length > b.length ? a.length : b.length;
  if (longest == 0) return 1;
  return 1 - editDistance(a, b) / longest;
}
