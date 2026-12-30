import 'package:flutter_test/flutter_test.dart';
import 'package:makbas_alsahn/core/format.dart';
import 'package:makbas_alsahn/data/ledger.dart';
import 'package:makbas_alsahn/data/models.dart';

final DateTime _d = DateTime(2026, 12, 10, 10);

List<Entry> _scenario() => <Entry>[
      // بضاعة بالدين من أبو خالد
      Entry(type: EntryType.goods, party: 'أبو خالد', category: 'gravel', amount: 1500000, paid: 0, quantity: 1, unit: 'نقلة', currency: AppCurrency.syp, at: _d),
      // دفعة من حسابه
      Entry(type: EntryType.pay, party: 'أبو خالد', category: 'gravel', amount: 1000000, settles: true, currency: AppCurrency.syp, at: _d),
      // بيعة، قبضنا جزء
      Entry(type: EntryType.sale, party: 'أبو محمود', product: 'b12', quantity: 1200, unitPrice: 2600, unitCost: 2100, paid: 1000000, currency: AppCurrency.syp, at: _d),
      // قبض على الحساب
      Entry(type: EntryType.collect, party: 'أبو محمود', amount: 2000000, settles: true, currency: AppCurrency.syp, at: _d),
      // مصروف مباشر (يومية)
      Entry(type: EntryType.pay, party: 'أحمد', category: 'labor', amount: 50000, currency: AppCurrency.syp, at: _d),
      // إنتاج
      Entry(type: EntryType.production, product: 'b12', quantity: 3000, currency: AppCurrency.syp, at: _d),
      // بالدولار
      Entry(type: EntryType.goods, party: 'معمل عدرا', category: 'cement', amount: 350, paid: 350, currency: AppCurrency.usd, at: _d),
    ];

void main() {
  test('حساب كل شخص (إلو / عليه)', () {
    final Map<String, PartyAccount> acc = computeAccounts(_scenario());
    final PartyAccount khaled = acc[normalizeName('أبو خالد')]!;
    expect(khaled.balance[AppCurrency.syp], 500000); // إلو
    expect(balanceText(khaled.balance[AppCurrency.syp]!, AppCurrency.syp), startsWith('إلو'));
    final PartyAccount mahmoud = acc[normalizeName('أبو محمود')]!;
    // البيعة 3,120,000 قبض منها مليون → عليه 2,120,000 ، ثم قبضنا مليونين → عليه 120,000
    expect(mahmoud.balance[AppCurrency.syp], -120000);
    expect(mahmoud.owesUs[AppCurrency.syp], 120000);
    final PartyAccount ahmad = acc[normalizeName('أحمد')]!;
    expect(ahmad.isSettled, isTrue);
    final PartyAccount adra = acc[normalizeName('معمل عدرا')]!;
    expect(adra.isSettled, isTrue);
  });

  test('ملخص الفترة: الصندوق والمصاريف والمبيعات', () {
    final PeriodSummary s = PeriodSummary(_scenario());
    expect(s.cashIn[AppCurrency.syp], 3000000);
    expect(s.cashOut[AppCurrency.syp], 1050000);
    expect(s.cashOut[AppCurrency.usd], 350);
    expect(s.expenses[AppCurrency.syp], 1550000); // البضاعة + اليومية (الدفعة من الحساب مو مصروف جديد)
    expect(s.salesValue[AppCurrency.syp], 3120000);
    expect(s.salesProfit[AppCurrency.syp], 600000);
    expect(s.salesDebt[AppCurrency.syp], 2120000);
    expect(s.goodsDebt[AppCurrency.syp], 1500000);
    expect(s.totalProduced, 3000);
    expect(s.net[AppCurrency.syp], 1950000);
  });

  test('المخزون = الإنتاج − المبيع', () {
    final Map<String, double> stock = computeStock(_scenario());
    expect(stock['b12'], 1800);
  });

  test('أجرة النقل على الزبون أو على المكبس', () {
    final Entry onCustomer = Entry(type: EntryType.sale, product: 'b15', quantity: 1000, unitPrice: 3000, unitCost: 2500,
        trips: 2, tripFee: 150000, transportPayer: TransportPayer.customer, currency: AppCurrency.syp, at: _d);
    expect(onCustomer.saleTotal, 3300000);
    expect(onCustomer.profit, 500000);
    expect(onCustomer.remaining, 0);
    final Entry onPlant = Entry(type: EntryType.sale, product: 'b15', quantity: 1000, unitPrice: 3000, unitCost: 2500,
        trips: 2, tripFee: 150000, transportPayer: TransportPayer.plant, currency: AppCurrency.syp, at: _d);
    expect(onPlant.saleTotal, 3000000);
    expect(onPlant.profit, 200000);
  });

  test('BalanceTotals', () {
    final BalanceTotals t = BalanceTotals(computeAccounts(_scenario()).values);
    expect(t.weOwe[AppCurrency.syp], 500000);
    expect(t.owedToUs[AppCurrency.syp], 120000);
  });
}
