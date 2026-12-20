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

/// نص مرتب لإرساله عبر واتساب.
String buildReportText(ReportSnapshot s) {
  final StringBuffer b = StringBuffer();
  b.writeln('*كشف الجرد - مكبس الصحن*');
  b.writeln('الفترة: ${s.periodLabel}');
  if (s.filterLabel != null) {
    b.writeln('الفلتر: ${s.filterLabel}');
  }
  b.writeln();
  b.writeln('*الملخص حسب القسم*');
  for (final PaymentCategory cat in PaymentCategory.all) {
    final Map<String, double> totals = s.categoryTotals[cat.key] ?? <String, double>{};
    b.writeln('• ${cat.title}: ${moneyLines(totals, s.fallbackCurrency).join(' + ')}');
  }
  b.writeln('------------------');
  b.writeln('*المجموع الكلي: ${moneyLines(s.grandTotals, s.fallbackCurrency).join(' + ')}*');
  if (s.filterLabel != null) {
    b.writeln(
      '*مجموع النتائج المعروضة (${s.rows.length} دفعة): '
      '${moneyLines(s.filteredTotals, s.fallbackCurrency).join(' + ')}*',
    );
  }
  b.writeln();
  b.writeln('*التفاصيل (${s.rows.length} دفعة)*');
  int i = 0;
  for (final Payment p in s.rows) {
    i++;
    final PaymentCategory cat = PaymentCategory.byKey(p.category);
    b.writeln('$i) ${cat.shortTitle} - ${p.name}');
    b.writeln('   المبلغ: ${formatMoney(p.amount, p.currency)}');
    final String details = (p.details ?? '').trim();
    if (details.isNotEmpty) {
      b.writeln('   التفاصيل: $details');
    }
    b.writeln('   التاريخ: ${formatDateTime(p.paidAt)}');
  }
  return b.toString().trimRight();
}
