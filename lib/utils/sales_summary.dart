import '../models/block.dart';
import '../models/production.dart';
import '../models/sale.dart';
import 'format.dart';

/// مجاميع مجموعة من المبيعات (كل مبلغ مجمّع حسب العملة).
class SalesSummary {
  SalesSummary(this.sales) {
    for (final Sale s in sales) {
      pieces[s.product] = (pieces[s.product] ?? 0) + s.pieces;
      counts[s.product] = (counts[s.product] ?? 0) + 1;
      addAmount(collected, s.currency, s.collected);
      addAmount(saleValue, s.currency, s.saleTotal);
      addAmount(cost, s.currency, s.costTotal);
      if (s.transportTotal > 0) {
        if (s.transportOnCustomer) {
          addAmount(transportOnCustomer, s.currency, s.transportTotal);
        } else {
          addAmount(transportOnPlant, s.currency, s.transportTotal);
        }
      }
      addAmount(profit, s.currency, s.profit);
      addAmount(collectedBy.putIfAbsent(s.product, () => <String, double>{}), s.currency, s.collected);
      addAmount(profitBy.putIfAbsent(s.product, () => <String, double>{}), s.currency, s.profit);
      trips += s.trips;
    }
  }

  final List<Sale> sales;
  final Map<String, int> pieces = <String, int>{};
  final Map<String, int> counts = <String, int>{};
  final Map<String, double> collected = <String, double>{};
  final Map<String, double> saleValue = <String, double>{};
  final Map<String, double> cost = <String, double>{};
  final Map<String, double> transportOnPlant = <String, double>{};
  final Map<String, double> transportOnCustomer = <String, double>{};
  final Map<String, double> profit = <String, double>{};
  final Map<String, Map<String, double>> collectedBy = <String, Map<String, double>>{};
  final Map<String, Map<String, double>> profitBy = <String, Map<String, double>>{};
  int trips = 0;

  int get totalPieces => pieces.values.fold(0, (int a, int b) => a + b);
}

/// صيغة عدد القطع: 1,250 قطعة
String formatPieces(int n) => '${formatNumber(n.toDouble())} قطعة';

String joinMoney(Map<String, double> m, String fallback) => moneyLines(m, fallback).join(' + ');

/// نص بيعة واحدة لمشاركتها على واتساب.
String buildSaleText(Sale s, {required bool internal}) {
  final BlockProduct p = BlockProduct.byKey(s.product);
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 مكبس الصحن - ${internal ? 'تفاصيل بيعة' : 'فاتورة بيع'}${s.id != null ? ' رقم ${s.id}' : ''}*');
  b.writeln('👤 الزبون: ${s.customer}');
  b.writeln('📅 التاريخ: ${formatDateTime(s.soldAt)}');
  b.writeln();
  b.writeln('• الصنف: ${p.title}');
  b.writeln('• العدد: ${formatPieces(s.pieces)}');
  b.writeln('• سعر القطعة: ${formatMoney(s.unitPrice, s.currency)}');
  b.writeln('• قيمة البلوك: ${formatMoney(s.saleTotal, s.currency)}');
  if (s.transportTotal > 0) {
    b.writeln(
      '• أجرة النقل: ${s.trips} نقلة × ${formatMoney(s.tripFee, s.currency)} = '
      '${formatMoney(s.transportTotal, s.currency)} (${s.transportOnCustomer ? 'على الزبون' : 'على المكبس'})',
    );
  }
  b.writeln('━━━━━━━━━━━━');
  b.writeln('*💰 المطلوب / المقبوض: ${formatMoney(s.collected, s.currency)}*');
  final String notes = (s.notes ?? '').trim();
  if (notes.isNotEmpty) {
    b.writeln('📝 $notes');
  }
  if (internal) {
    b.writeln();
    b.writeln('تكلفة القطعة: ${formatMoney(s.unitCost, s.currency)}');
    b.writeln('التكلفة الكلية: ${formatMoney(s.costTotal, s.currency)}');
    b.writeln('*📈 صافي الربح: ${formatMoney(s.profit, s.currency)}*');
  }
  return b.toString().trimRight();
}

/// نص جرد المبيعات لفترة.
String buildSalesReportText(String periodLabel, SalesSummary sum, String fallback) {
  final StringBuffer b = StringBuffer();
  b.writeln('*🧱 جرد المبيعات - مكبس الصحن*');
  b.writeln('📅 الفترة: $periodLabel');
  b.writeln('عدد البيعات: ${sum.sales.length}  •  مجموع القطع: ${formatPieces(sum.totalPieces)}');
  b.writeln();
  for (final BlockProduct p in BlockProduct.all) {
    final int q = sum.pieces[p.key] ?? 0;
    if (q == 0) continue;
    b.writeln('*▪️ ${p.title}*: ${formatPieces(q)}');
    b.writeln('   القبض: ${joinMoney(sum.collectedBy[p.key] ?? <String, double>{}, fallback)}');
    b.writeln('   الربح: ${joinMoney(sum.profitBy[p.key] ?? <String, double>{}, fallback)}');
  }
  b.writeln('━━━━━━━━━━━━');
  b.writeln('*💰 مجموع القبض: ${joinMoney(sum.collected, fallback)}*');
  b.writeln('التكلفة: ${joinMoney(sum.cost, fallback)}');
  if (sum.transportOnPlant.isNotEmpty) {
    b.writeln('نقل على المكبس: ${joinMoney(sum.transportOnPlant, fallback)}');
  }
  if (sum.transportOnCustomer.isNotEmpty) {
    b.writeln('نقل على الزبائن: ${joinMoney(sum.transportOnCustomer, fallback)}');
  }
  b.writeln('*📈 صافي الربح: ${joinMoney(sum.profit, fallback)}*');
  if (sum.sales.isNotEmpty) {
    b.writeln();
    b.writeln('*التفاصيل*');
    int i = 0;
    for (final Sale s in sum.sales) {
      i++;
      final BlockProduct p = BlockProduct.byKey(s.product);
      b.writeln('$i) ${s.customer} — ${p.title} — ${formatPieces(s.pieces)}');
      b.writeln('   قبض: ${formatMoney(s.collected, s.currency)}  •  ربح: ${formatMoney(s.profit, s.currency)}');
      b.writeln('   🕒 ${formatDateTime(s.soldAt)}');
    }
  }
  return b.toString().trimRight();
}

/// مجموع الإنتاج لكل نوع.
Map<String, int> productionTotals(List<ProductionEntry> list) {
  final Map<String, int> m = <String, int>{};
  for (final ProductionEntry e in list) {
    m[e.product] = (m[e.product] ?? 0) + e.quantity;
  }
  return m;
}
