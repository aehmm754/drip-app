import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../models/sale.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/actions.dart';
import '../utils/format.dart';
import '../utils/sale_actions.dart';
import '../utils/sales_summary.dart';
import '../widgets/common.dart';
import '../widgets/payment_tile.dart';

/// الرئيسية: أزرار الأقسام الأربعة + إجمالي الشهر + آخر الدفعات.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenReport,
    required this.onOpenSales,
    required this.onOpenProduction,
  });

  final VoidCallback onOpenReport;
  final VoidCallback onOpenSales;
  final VoidCallback onOpenProduction;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _loadedRevision = -1;
  bool _loading = true;
  List<Payment> _recent = const <Payment>[];
  Map<String, double> _monthTotals = const <String, double>{};
  Map<String, Map<String, double>> _catTotals = const <String, Map<String, double>>{};
  int _monthCount = 0;
  SalesSummary _sales = SalesSummary(const <Sale>[]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppController c = AppScope.of(context);
    if (c.revision != _loadedRevision) {
      _loadedRevision = c.revision;
      _load(c);
    }
  }

  Future<void> _load(AppController c) async {
    final DateTime now = DateTime.now();
    final DateTime from = DateTime(now.year, now.month);
    final DateTime to = DateTime(now.year, now.month + 1);
    final List<Payment> month = await c.database.paymentsBetween(from, to);
    final List<Payment> recent = await c.database.recentPayments(8);
    final List<Sale> sales = await c.database.salesBetween(from, to);
    final Map<String, double> totals = <String, double>{};
    final Map<String, Map<String, double>> byCat = <String, Map<String, double>>{};
    for (final Payment p in month) {
      addAmount(totals, p.currency, p.amount);
      addAmount(byCat.putIfAbsent(p.category, () => <String, double>{}), p.currency, p.amount);
    }
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _monthTotals = totals;
      _catTotals = byCat;
      _monthCount = month.length;
      _sales = SalesSummary(sales);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final double top = MediaQuery.of(context).padding.top;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _buildHeader(top, c),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionTitle('المبيعات والإنتاج'),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.add_shopping_cart_rounded,
                        title: 'بيعة جديدة',
                        subtitle: 'بلوك 12 • 15 • هوردي',
                        primary: true,
                        onTap: () => openNewSale(context),
                        onLongPress: widget.onOpenSales,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.factory_rounded,
                        title: 'تسجيل إنتاج',
                        subtitle: 'يومي أو لأي فترة',
                        primary: false,
                        onTap: () => openProductionSheet(context),
                        onLongPress: widget.onOpenProduction,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionTitle('سجّل دفعة (مصاريف)'),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.88,
                  children: <Widget>[
                    for (final PaymentCategory cat in PaymentCategory.all)
                      _CategoryCard(
                        category: cat,
                        monthLines: moneyLines(_catTotals[cat.key] ?? const <String, double>{}, c.currency),
                        onTap: () => openAddPayment(context, cat),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SectionTitle(
                  'آخر الدفعات',
                  trailing: TextButton.icon(
                    onPressed: widget.onOpenReport,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.orangeDark,
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    icon: const Icon(Icons.receipt_long, size: 20),
                    label: const Text('الجرد الكامل'),
                  ),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_recent.isEmpty)
                  const AppCard(
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      message: 'لا توجد دفعات بعد.\nاضغط على أحد الأقسام بالأعلى لتسجيل أول دفعة.',
                    ),
                  )
                else
                  for (final Payment p in _recent)
                    PaymentTile(
                      payment: p,
                      onEdit: () => openEditPayment(context, p),
                      onDelete: () => deletePaymentFlow(context, p),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(double top, AppController c) {
    final DateTime now = DateTime.now();
    final List<String> lines = moneyLines(_monthTotals, c.currency);
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 16, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[AppColors.navyLight, AppColors.navy, AppColors.navyDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.orange,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.asset('assets/icon/app_icon.png', width: 56, height: 56),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'مكبس الصحن',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      'دفتر المصاريف والدفعات',
                      style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(20),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withAlpha(34)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${kMonthNames[now.month - 1]} ${now.year}',
                        style: const TextStyle(
                          color: AppColors.navyDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$_monthCount دفعة هذا الشهر',
                      style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'مصاريف الشهر',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                MoneyLines(
                  lines: lines,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: widget.onOpenSales,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'مبيعات الشهر (${_sales.sales.length} بيعة)',
                          style: const TextStyle(color: AppColors.navyDark, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        MoneyLines(
                          lines: moneyLines(_sales.collected, c.currency),
                          style: const TextStyle(color: AppColors.navyDark, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        const Text(
                          'صافي الربح',
                          style: TextStyle(color: AppColors.navyDark, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        MoneyLines(
                          lines: moneyLines(_sales.profit, c.currency),
                          alignment: CrossAxisAlignment.end,
                          style: const TextStyle(color: AppColors.navyDark, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.monthLines,
    required this.onTap,
  });

  final PaymentCategory category;
  final List<String> monthLines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x331B3556), blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(24),
        color: AppColors.navy,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.orange.withAlpha(60),
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: <Color>[AppColors.navyLight, AppColors.navyDark],
              ),
            ),
            child: Stack(
              children: <Widget>[
                // شريط لون القسم
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  child: Container(height: 5, color: category.color),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: category.color,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(category.icon, color: Colors.white, size: 27),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        category.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.topStart,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.topStart,
                            child: MoneyLines(
                              lines: monthLines,
                              style: const TextStyle(
                                color: AppColors.orange,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.orange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(Icons.add_rounded, color: AppColors.navyDark, size: 20),
                            SizedBox(width: 4),
                            Text(
                              'إضافة دفعة',
                              style: TextStyle(
                                color: AppColors.navyDark,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.primary,
    required this.onTap,
    required this.onLongPress,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool primary;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final Color bg = primary ? AppColors.orange : AppColors.navy;
    final Color fg = primary ? AppColors.navyDark : Colors.white;
    final Color iconBg = primary ? AppColors.navy : AppColors.orange;
    final Color iconFg = primary ? AppColors.orange : AppColors.navyDark;
    return Material(
      color: bg,
      elevation: 3,
      shadowColor: bg.withAlpha(120),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: iconFg, size: 25),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: TextStyle(color: fg, fontSize: 16.5, fontWeight: FontWeight.w700)),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg.withAlpha(190), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
