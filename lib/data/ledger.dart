import '../core/format.dart';
import 'models.dart';

/// ملخص مجموعة عمليات (فترة أو نتيجة فلترة). كل المبالغ مجمّعة حسب العملة.
class PeriodSummary {
  PeriodSummary(this.entries) {
    for (final Entry e in entries) {
      counts[e.type] = (counts[e.type] ?? 0) + 1;
      if (e.cashIn != 0) addAmount(cashIn, e.currency, e.cashIn);
      if (e.cashOut != 0) addAmount(cashOut, e.currency, e.cashOut);
      final double exp = e.expense;
      if (exp != 0) {
        addAmount(expenses, e.currency, exp);
        addAmount(
          expenseBy.putIfAbsent(e.category ?? ExpenseCategory.other.key, () => <String, double>{}),
          e.currency,
          exp,
        );
      }
      switch (e.type) {
        case EntryType.pay:
          addAmount(paid, e.currency, e.amount);
          break;
        case EntryType.collect:
          addAmount(collected, e.currency, e.amount);
          break;
        case EntryType.goods:
          addAmount(goods, e.currency, e.amount);
          if (e.remaining > 0.005) addAmount(goodsDebt, e.currency, e.remaining);
          break;
        case EntryType.sale:
          {
          final String p = e.product ?? BlockProduct.b12.key;
          piecesSold[p] = (piecesSold[p] ?? 0) + e.pieces;
          addAmount(salesValue, e.currency, e.saleTotal);
          addAmount(salesProfit, e.currency, e.profit);
          addAmount(salesCost, e.currency, e.costTotal);
          addAmount(salesBy.putIfAbsent(p, () => <String, double>{}), e.currency, e.saleTotal);
          addAmount(profitBy.putIfAbsent(p, () => <String, double>{}), e.currency, e.profit);
          if (e.transportTotal > 0) {
            addAmount(
              e.transportOnCustomer ? transportOnCustomer : transportOnPlant,
              e.currency,
              e.transportTotal,
            );
          }
          if (e.remaining > 0.005) addAmount(salesDebt, e.currency, e.remaining);
          }
          break;
        case EntryType.production:
          {
            final String p = e.product ?? BlockProduct.b12.key;
            produced[p] = (produced[p] ?? 0) + e.pieces;
          }
          break;
      }
    }
  }

  final List<Entry> entries;
  final Map<EntryType, int> counts = <EntryType, int>{};

  /// المقبوض (داخل للصندوق).
  final Map<String, double> cashIn = <String, double>{};

  /// المدفوع (طالع من الصندوق).
  final Map<String, double> cashOut = <String, double>{};

  /// المصاريف (قيمة البضاعة المستلمة + التسليمات المباشرة).
  final Map<String, double> expenses = <String, double>{};
  final Map<String, Map<String, double>> expenseBy = <String, Map<String, double>>{};

  final Map<String, double> paid = <String, double>{};
  final Map<String, double> collected = <String, double>{};
  final Map<String, double> goods = <String, double>{};
  final Map<String, double> goodsDebt = <String, double>{};

  final Map<String, double> piecesSold = <String, double>{};
  final Map<String, double> produced = <String, double>{};
  final Map<String, double> salesValue = <String, double>{};
  final Map<String, double> salesProfit = <String, double>{};
  final Map<String, double> salesCost = <String, double>{};
  final Map<String, double> salesDebt = <String, double>{};
  final Map<String, Map<String, double>> salesBy = <String, Map<String, double>>{};
  final Map<String, Map<String, double>> profitBy = <String, Map<String, double>>{};
  final Map<String, double> transportOnPlant = <String, double>{};
  final Map<String, double> transportOnCustomer = <String, double>{};

  /// صافي الصندوق = المقبوض − المدفوع.
  Map<String, double> get net => subtractMaps(cashIn, cashOut);

  int count(EntryType t) => counts[t] ?? 0;

  double get totalPiecesSold => piecesSold.values.fold(0, (double a, double b) => a + b);
  double get totalProduced => produced.values.fold(0, (double a, double b) => a + b);
}

/// يحسب حسابات كل الأشخاص من قائمة عمليات (المفتاح: الاسم الموحّد).
Map<String, PartyAccount> computeAccounts(Iterable<Entry> entries) {
  final Map<String, PartyAccount> map = <String, PartyAccount>{};
  for (final Entry e in entries) {
    final String name = cleanName(e.party ?? '');
    if (name.isEmpty) continue;
    final PartyAccount acc = map.putIfAbsent(normalizeName(name), () => PartyAccount(name));
    acc.add(e);
  }
  return map;
}

/// مخزون كل نوع = كل الإنتاج − كل المبيع.
Map<String, double> computeStock(Iterable<Entry> entries) {
  final Map<String, double> stock = <String, double>{};
  for (final Entry e in entries) {
    if (e.type != EntryType.production && e.type != EntryType.sale) continue;
    final String p = e.product ?? BlockProduct.b12.key;
    final double q = e.type == EntryType.production ? e.pieces : -e.pieces;
    stock[p] = (stock[p] ?? 0) + q;
  }
  return stock;
}

/// مجموع الأرصدة: [weOwe] إلنا للناس (علينا)، [owedToUs] إلنا عند الناس.
class BalanceTotals {
  BalanceTotals(Iterable<PartyAccount> accounts) {
    for (final PartyAccount a in accounts) {
      a.balance.forEach((String c, double v) {
        if (v > 0.005) addAmount(weOwe, c, v);
        if (v < -0.005) addAmount(owedToUs, c, -v);
      });
    }
  }

  final Map<String, double> weOwe = <String, double>{};
  final Map<String, double> owedToUs = <String, double>{};
}
