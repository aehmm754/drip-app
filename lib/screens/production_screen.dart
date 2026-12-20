import 'package:flutter/material.dart';

import '../models/block.dart';
import '../models/production.dart';
import '../models/sale.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/sale_actions.dart';
import '../utils/sales_summary.dart';
import '../utils/share_helpers.dart';
import '../widgets/common.dart';

/// سجل الإنتاج: كم أنتجت من كل نوع (يومي أو لأي فترة) + المخزون المتوفر.
class ProductionScreen extends StatefulWidget {
  const ProductionScreen({super.key});

  @override
  State<ProductionScreen> createState() => _ProductionScreenState();
}

class _ProductionScreenState extends State<ProductionScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _all = false;
  List<ProductionEntry> _items = const <ProductionEntry>[];
  Map<String, int> _soldPeriod = const <String, int>{};
  Map<String, int> _producedAll = const <String, int>{};
  Map<String, int> _soldAll = const <String, int>{};
  bool _loading = true;
  int _loadedRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppController c = AppScope.of(context);
    if (c.revision != _loadedRevision) {
      _loadedRevision = c.revision;
      _reload(c);
    }
  }

  String get _periodLabel => _all ? 'كل الفترات' : monthTitle(_month);

  Future<void> _reload(AppController c) async {
    final DateTime from = _all ? DateTime(2000) : DateTime(_month.year, _month.month);
    final DateTime to = _all ? DateTime(2200) : DateTime(_month.year, _month.month + 1);
    final List<ProductionEntry> rows = await c.database.productionBetween(from, to);
    final List<Sale> sales = await c.database.salesBetween(from, to);
    final Map<String, int> producedAll = await c.database.producedAll();
    final Map<String, int> soldAll = await c.database.soldPiecesAll();
    if (!mounted) return;
    setState(() {
      _items = rows;
      _soldPeriod = SalesSummary(sales).pieces;
      _producedAll = producedAll;
      _soldAll = soldAll;
      _loading = false;
    });
  }

  Future<void> _share() async {
    final Map<String, int> produced = productionTotals(_items);
    final StringBuffer b = StringBuffer();
    b.writeln('*🧱 الإنتاج - مكبس الصحن*');
    b.writeln('📅 الفترة: $_periodLabel');
    b.writeln();
    for (final BlockProduct p in BlockProduct.all) {
      b.writeln('• ${p.title}: إنتاج ${formatPieces(produced[p.key] ?? 0)}  •  مبيع ${formatPieces(_soldPeriod[p.key] ?? 0)}');
    }
    b.writeln();
    b.writeln('*📦 المخزون المتوفر حالياً*');
    for (final BlockProduct p in BlockProduct.all) {
      b.writeln('• ${p.title}: ${formatPieces((_producedAll[p.key] ?? 0) - (_soldAll[p.key] ?? 0))}');
    }
    await shareText(b.toString().trimRight(), subject: 'الإنتاج - $_periodLabel');
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final Map<String, int> produced = productionTotals(_items);

    return Scaffold(
      appBar: brandAppBar(
        'الإنتاج',
        subtitle: 'كم أنتجت من كل نوع',
        actions: <Widget>[
          IconButton(tooltip: 'مشاركة', onPressed: _share, icon: const Icon(Icons.share)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openProductionSheet(context),
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.navyDark,
        icon: const Icon(Icons.add_rounded),
        label: const Text('تسجيل إنتاج', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              children: <Widget>[
                MonthBar(
                  month: _month,
                  allMode: _all,
                  onMonthChanged: (DateTime m) {
                    setState(() => _month = m);
                    _reload(c);
                  },
                  onAllModeChanged: (bool v) {
                    setState(() => _all = v);
                    _reload(c);
                  },
                ),
                const SizedBox(height: 12),
                _buildPeriodCard(produced),
                const SizedBox(height: 12),
                _buildStockCard(),
                const SizedBox(height: 6),
                SectionTitle('سجل الإنتاج (${_items.length})'),
                if (_items.isEmpty)
                  const AppCard(
                    child: EmptyState(
                      icon: Icons.factory_outlined,
                      message: 'لا يوجد إنتاج مسجل في هذه الفترة.\nسجّل كل يوم، أو مجموع أسبوع أو شهر، كما يناسبك.',
                    ),
                  )
                else
                  for (final ProductionEntry e in _items) _tile(e),
              ],
            ),
    );
  }

  Widget _buildPeriodCard(Map<String, int> produced) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[AppColors.navyLight, AppColors.navyDark],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'إنتاج $_periodLabel',
            style: const TextStyle(color: AppColors.orange, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (final BlockProduct p in BlockProduct.all) ...<Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withAlpha(30)),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(p.title, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatNumber((produced[p.key] ?? 0).toDouble()),
                            style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          'مبيع: ${formatNumber((_soldPeriod[p.key] ?? 0).toDouble())}',
                          style: const TextStyle(color: AppColors.orange, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
                if (p != BlockProduct.all.last) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStockCard() {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.inventory_rounded, color: AppColors.orangeDark),
              SizedBox(width: 8),
              Text(
                'المخزون المتوفر حالياً',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.navy),
              ),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'كل الإنتاج المسجل ناقص كل المبيعات',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          for (final BlockProduct p in BlockProduct.all)
            Builder(
              builder: (BuildContext context) {
                final int stock = (_producedAll[p.key] ?? 0) - (_soldAll[p.key] ?? 0);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: <Widget>[
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: p.color, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      Text(
                        formatPieces(stock),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: stock < 0 ? AppColors.danger : AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _tile(ProductionEntry e) {
    final BlockProduct p = BlockProduct.byKey(e.product);
    final String notes = (e.notes ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: const Color(0x331B3556),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openProductionSheet(context, editing: e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(14)),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      p.shortTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${p.title}: ${formatPieces(e.quantity)}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                      Text(
                        '${kWeekdayName(e.producedAt)}  ${formatDate(e.producedAt)}',
                        style: const TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                      if (notes.isNotEmpty) Text(notes, style: const TextStyle(fontSize: 14, color: AppColors.text)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'خيارات',
                  icon: const Icon(Icons.more_vert, color: AppColors.navy),
                  onSelected: (String v) {
                    if (v == 'edit') openProductionSheet(context, editing: e);
                    if (v == 'delete') deleteProductionFlow(context, e);
                  },
                  itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'edit', child: Text('تعديل')),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('حذف', style: TextStyle(color: AppColors.danger)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
