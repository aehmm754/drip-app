import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/actions.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/payment_tile.dart';

/// الرئيسية: أزرار الأقسام الأربعة + إجمالي الشهر + آخر الدفعات.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenReport});

  final VoidCallback onOpenReport;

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
                const SectionTitle('سجّل دفعة جديدة'),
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
                  'إجمالي مصاريف الشهر',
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
