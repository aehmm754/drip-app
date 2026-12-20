import '../models/category.dart';
import '../models/payment.dart';
import 'format.dart';

/// لقطة من بيانات الجرد الحالية (للتصدير كنص أو PDF).
class ReportSnapshot {
  const ReportSnapshot({
    required this.periodLabel,
    required this.filterLabel,
    required this.categoryTotals,
    required this.grandTotals,
    required this.filteredTotals,
    required this.rows,
    required this.fallbackCurrency,
  });

  /// مثال: "كانون الأول 2026"
  final String periodLabel;

  /// وصف الفلاتر الفعالة (null إن لم يوجد فلتر).
  final String? filterLabel;

  /// مجموع كل قسم لكل عملة (للفترة كاملة).
  final Map<String, Map<String, double>> categoryTotals;

  /// المجموع الكلي للفترة لكل عملة.
  final Map<String, double> grandTotals;

  /// مجموع الدفعات المعروضة بعد الفلاتر.
  final Map<String, double> filteredTotals;

  /// الدفعات المعروضة بعد الفلاتر (الأحدث أولاً).
  final List<Payment> rows;

  final String fallbackCurrency;
}

/// نص مرتب لإرساله عبر واتساب: ملخص، ثم كل قسم لحاله، ثم مجموع كل شخص.
String buildReportText(ReportSnapshot s) {
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 كشف جرد - مكبس الصحن*');
  b.writeln('📅 الفترة: ${s.periodLabel}');
  if (s.filterLabel != null) {
    b.writeln('🔎 الفلتر: ${s.filterLabel}');
  }
  b.writeln();
  b.writeln('*الملخص حسب القسم*');
  for (final PaymentCategory cat in PaymentCategory.all) {
    final Map<String, double> totals = s.categoryTotals[cat.key] ?? <String, double>{};
    b.writeln('• ${cat.title}: ${moneyLines(totals, s.fallbackCurrency).join(' + ')}');
  }
  b.writeln('━━━━━━━━━━━━');
  b.writeln('*💰 المجموع الكلي: ${moneyLines(s.grandTotals, s.fallbackCurrency).join(' + ')}*');
  if (s.filterLabel != null) {
    b.writeln(
      '*مجموع المطابق للفلتر (${s.rows.length} دفعة): '
      '${moneyLines(s.filteredTotals, s.fallbackCurrency).join(' + ')}*',
    );
  }

  for (final PaymentCategory cat in PaymentCategory.all) {
    final List<Payment> list = s.rows.where((Payment p) => p.category == cat.key).toList()
      ..sort((Payment a, Payment b) => a.paidAt.compareTo(b.paidAt));
    if (list.isEmpty) continue;
    b.writeln();
    b.writeln('*▪️ ${cat.title} (${list.length} دفعة)*');
    final Map<String, double> sub = <String, double>{};
    int i = 0;
    for (final Payment p in list) {
      i++;
      addAmount(sub, p.currency, p.amount);
      b.writeln('$i) ${p.name} — ${formatMoney(p.amount, p.currency)}');
      final String details = (p.details ?? '').trim();
      if (details.isNotEmpty) {
        b.writeln('   📝 $details');
      }
      b.writeln('   🕒 ${formatDateTime(p.paidAt)}');
    }
    b.writeln('   *مجموع ${cat.shortTitle}: ${moneyLines(sub, s.fallbackCurrency).join(' + ')}*');
  }

  if (s.rows.isNotEmpty) {
    final Map<String, String> display = <String, String>{};
    final Map<String, Map<String, double>> totals = <String, Map<String, double>>{};
    final Map<String, int> counts = <String, int>{};
    for (final Payment p in s.rows) {
      final String key = normalizeName(p.name);
      display.putIfAbsent(key, () => p.name);
      addAmount(totals.putIfAbsent(key, () => <String, double>{}), p.currency, p.amount);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final List<String> keys = totals.keys.toList()
      ..sort((String a, String b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    b.writeln();
    b.writeln('*👥 مجموع كل شخص*');
    for (final String k in keys) {
      b.writeln('• ${display[k]} (${counts[k]} دفعة): ${moneyLines(totals[k]!, s.fallbackCurrency).join(' + ')}');
    }
  }
  return b.toString().trimRight();
}
