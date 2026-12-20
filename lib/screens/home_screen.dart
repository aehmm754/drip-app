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
    for (final Payment p in month) {
      addAmount(totals, p.currency, p.amount);
    }
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _monthTotals = totals;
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
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.0,
                  children: <Widget>[
                    for (final PaymentCategory cat in PaymentCategory.all)
                      _CategoryCard(
                        category: cat,
                        onTap: () => openAddPayment(context, cat),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SectionTitle(
                  'آخر الدفعات',
                  trailing: TextButton(
                    onPressed: widget.onOpenReport,
                    child: const Text('عرض الجرد'),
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
      padding: EdgeInsets.fromLTRB(20, top + 18, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.navy, AppColors.navyDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/icon/app_icon.png', width: 54, height: 54),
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
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'تسجيل المصاريف والدفعات',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(24),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'إجمالي دفعات ${kMonthNames[now.month - 1]} ${now.year}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                MoneyLines(
                  lines: lines,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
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
  const _CategoryCard({required this.category, required this.onTap});

  final PaymentCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: category.color,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(46),
                  shape: BoxShape.circle,
                ),
                child: Icon(category.icon, color: Colors.white, size: 27),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    category.title,
                    maxLines: 2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    children: <Widget>[
                      Icon(Icons.add_circle_outline, color: Colors.white70, size: 16),
                      SizedBox(width: 4),
                      Text(
                        'إضافة دفعة',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
