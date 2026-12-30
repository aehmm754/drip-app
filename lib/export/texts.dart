import '../core/format.dart';
import '../data/ledger.dart';
import '../data/models.dart';

/// جملة تصف العملية بالعربي (للتأكيد والمشاركة).
String entrySentence(Entry e) {
  final String party = (e.party ?? '').trim();
  switch (e.type) {
    case EntryType.pay:
      {
        final String cat = e.category == null ? '' : ' — ${ExpenseCategory.byKey(e.category).title}';
        return 'تسليم ${formatMoney(e.amount, e.currency)}'
            '${party.isEmpty ? '' : ' إلى $party'}$cat${e.settles ? ' (من الحساب)' : ''}';
      }
    case EntryType.collect:
      return 'قبض ${formatMoney(e.amount, e.currency)}${party.isEmpty ? '' : ' من $party'}'
          '${e.settles ? '' : ' (إيراد)'}';
    case EntryType.goods:
      {
        final String qty = e.quantity == null ? '' : ' ${formatQty(e.quantity!)} ${e.unit ?? ''}'.trimRight();
        final String cat = e.category == null ? '' : ' ${ExpenseCategory.byKey(e.category).title}';
        final String rest = e.remaining > 0.005 ? ' — الباقي ${formatMoney(e.remaining, e.currency)}' : ' — مدفوعة';
        return 'استلام$qty$cat${party.isEmpty ? '' : ' من $party'} بقيمة ${formatMoney(e.amount, e.currency)}$rest';
      }
    case EntryType.sale:
      {
        final String p = BlockProduct.byKey(e.product).title;
        final String rest = e.remaining > 0.005 ? ' — دين ${formatMoney(e.remaining, e.currency)}' : '';
        return 'بيع ${formatQty(e.pieces)} $p${party.isEmpty ? '' : ' إلى $party'}'
            ' × ${formatNumber(e.unitPrice ?? 0)} = ${formatMoney(e.saleTotal, e.currency)}$rest';
      }
    case EntryType.production:
      return 'إنتاج ${formatQty(e.pieces)} ${BlockProduct.byKey(e.product).title}';
  }
}

String _join(Map<String, double> m, String fb) => moneyLines(m, fb).join(' + ');

/// إيصال نصي لعملية واحدة (واتساب).
String buildEntryText(Entry e) {
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 مكبس الصحن*');
  b.writeln('*${e.type.title}*${e.id != null ? ' رقم ${e.id}' : ''}');
  b.writeln('📅 ${formatDateTime(e.at)}');
  final String party = (e.party ?? '').trim();
  if (party.isNotEmpty) b.writeln('👤 $party');
  switch (e.type) {
    case EntryType.sale:
      b.writeln('• ${BlockProduct.byKey(e.product).title}: ${formatQty(e.pieces)} قطعة × ${formatMoney(e.unitPrice ?? 0, e.currency)}');
      b.writeln('• قيمة البلوك: ${formatMoney(e.saleValue, e.currency)}');
      if (e.transportTotal > 0) {
        b.writeln('• النقل: ${e.trips ?? 0} نقلة × ${formatMoney(e.tripFee ?? 0, e.currency)}'
            ' (${e.transportOnCustomer ? 'على الزبون' : 'على المكبس'})');
      }
      b.writeln('*💰 المطلوب: ${formatMoney(e.saleTotal, e.currency)}*');
      b.writeln('المدفوع: ${formatMoney(e.paidNow, e.currency)}');
      if (e.remaining > 0.005) b.writeln('*الباقي: ${formatMoney(e.remaining, e.currency)}*');
      break;
    case EntryType.goods:
      if (e.category != null) b.writeln('• ${ExpenseCategory.byKey(e.category).title}');
      if (e.quantity != null) b.writeln('• الكمية: ${formatQty(e.quantity!)} ${e.unit ?? ''}');
      b.writeln('*💰 القيمة: ${formatMoney(e.amount, e.currency)}*');
      b.writeln('المدفوع: ${formatMoney(e.paidNow, e.currency)}');
      if (e.remaining > 0.005) b.writeln('*الباقي: ${formatMoney(e.remaining, e.currency)}*');
      break;
    case EntryType.pay:
    case EntryType.collect:
      if (e.category != null && e.type == EntryType.pay) b.writeln('• ${ExpenseCategory.byKey(e.category).title}');
      b.writeln('*💰 ${formatMoney(e.amount, e.currency)}*');
      break;
    case EntryType.production:
      b.writeln('• ${BlockProduct.byKey(e.product).title}: ${formatQty(e.pieces)} قطعة');
      break;
  }
  final String details = (e.details ?? '').trim();
  if (details.isNotEmpty) b.writeln('📝 $details');
  return b.toString().trimRight();
}

/// نص جرد فترة (واتساب).
String buildPeriodText({
  required String periodLabel,
  String? filterLabel,
  required PeriodSummary s,
  required String fallback,
}) {
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 جرد مكبس الصحن*');
  b.writeln('📅 $periodLabel');
  if (filterLabel != null) b.writeln('🔎 $filterLabel');
  b.writeln();
  b.writeln('*الصندوق*');
  b.writeln('• المقبوض: ${_join(s.cashIn, fallback)}');
  b.writeln('• المدفوع: ${_join(s.cashOut, fallback)}');
  b.writeln('• الصافي: ${_join(s.net, fallback)}');
  if (s.expenses.isNotEmpty) {
    b.writeln();
    b.writeln('*المصاريف*');
    for (final ExpenseCategory c in ExpenseCategory.all) {
      final Map<String, double>? m = s.expenseBy[c.key];
      if (m == null || isZeroMap(m)) continue;
      b.writeln('• ${c.title}: ${_join(m, fallback)}');
    }
    b.writeln('*المجموع: ${_join(s.expenses, fallback)}*');
  }
  if (s.count(EntryType.sale) > 0) {
    b.writeln();
    b.writeln('*المبيعات (${s.count(EntryType.sale)} بيعة)*');
    for (final BlockProduct p in BlockProduct.all) {
      final double q = s.piecesSold[p.key] ?? 0;
      if (q == 0) continue;
      b.writeln('• ${p.title}: ${formatQty(q)} قطعة — ${_join(s.salesBy[p.key] ?? <String, double>{}, fallback)}');
    }
    b.writeln('• قيمة المبيعات: ${_join(s.salesValue, fallback)}');
    if (s.salesDebt.isNotEmpty) b.writeln('• منها دين: ${_join(s.salesDebt, fallback)}');
    b.writeln('*📈 ربح المبيعات: ${_join(s.salesProfit, fallback)}*');
  }
  if (s.totalProduced > 0) {
    b.writeln();
    b.writeln('*الإنتاج*');
    for (final BlockProduct p in BlockProduct.all) {
      final double q = s.produced[p.key] ?? 0;
      if (q > 0) b.writeln('• ${p.title}: ${formatQty(q)} قطعة');
    }
  }
  b.writeln();
  b.writeln('*التفاصيل (${s.entries.length} عملية)*');
  int i = 0;
  for (final Entry e in s.entries.reversed) {
    i++;
    b.writeln('$i) ${formatDate(e.at)} — ${entrySentence(e)}');
    final String d = (e.details ?? '').trim();
    if (d.isNotEmpty) b.writeln('   📝 $d');
  }
  return b.toString().trimRight();
}

/// كشف حساب شخص (واتساب).
String buildPartyText(PartyAccount acc, List<Entry> entries, String fallback) {
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 مكبس الصحن — كشف حساب*');
  b.writeln('👤 ${acc.name}');
  b.writeln('📅 ${formatDate(DateTime.now())}');
  b.writeln();
  final List<Entry> sorted = List<Entry>.from(entries)..sort((Entry a, Entry b) => a.at.compareTo(b.at));
  final Map<String, double> running = <String, double>{};
  int i = 0;
  for (final Entry e in sorted) {
    i++;
    addAmount(running, e.currency, e.balanceEffect);
    b.writeln('$i) ${formatDate(e.at)} — ${entrySentence(e)}');
    if (e.balanceEffect != 0) {
      b.writeln('   الرصيد: ${balanceText(running[e.currency] ?? 0, e.currency)}');
    }
  }
  b.writeln('━━━━━━━━━━━━');
  if (acc.isSettled) {
    b.writeln('*الحساب مسدّد ✅*');
  } else {
    acc.balance.forEach((String c, double v) {
      if (v.abs() > 0.005) b.writeln('*${balanceText(v, c)}*');
    });
  }
  return b.toString().trimRight();
}
