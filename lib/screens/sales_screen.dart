import 'package:flutter/material.dart';

import '../models/block.dart';
import '../models/production.dart';
import '../models/sale.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/report_pdf.dart';
import '../utils/sale_actions.dart';
import '../utils/sales_summary.dart';
import '../utils/share_helpers.dart';
import '../widgets/common.dart';
import '../widgets/sale_tile.dart';

/// المبيعات: تسجيل البيعات + جرد المبيعات والأرباح.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _all = false;
  String _product = 'all';
  List<Sale> _items = const <Sale>[];
  List<ProductionEntry> _production = const <ProductionEntry>[];
  bool _loading = true;
  bool _exporting = false;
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

  (DateTime, DateTime) _range() {
    if (_all) return (DateTime(2000), DateTime(2200));
    return (DateTime(_month.year, _month.month), DateTime(_month.year, _month.month + 1));
  }

  String get _periodLabel => _all ? 'كل الفترات' : monthTitle(_month);

  Future<void> _reload(AppController c) async {
    final (DateTime, DateTime) r = _range();
    final List<Sale> rows = await c.database.salesBetween(r.$1, r.$2);
    final List<ProductionEntry> prod = await c.database.productionBetween(r.$1, r.$2);
    if (!mounted) return;
    setState(() {
      _items = rows;
      _production = prod;
      _loading = false;
    });
  }

  List<Sale> get _filtered =>
      _product == 'all' ? _items : _items.where((Sale s) => s.product == _product).toList();

  Future<void> _exportPdf() async {
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final List<Sale> rows = _filtered;
    if (rows.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('لا توجد مبيعات في هذه الفترة')));
      return;
    }
    setState(() => _exporting = true);
    try {
      final String filter = _product == 'all' ? '' : ' - ${BlockProduct.byKey(_product).title}';
      final bytes = await buildSalesReportPdf(
        periodLabel: '$_periodLabel$filter',
        summary: SalesSummary(rows),
        production: productionTotals(_production),
        fallbackCurrency: c.currency,
      );
      final String suffix = _all ? 'all' : '${_month.year}-${two(_month.month)}';
      await shareBytesAsFile(bytes, 'makbas_sales_$suffix.pdf', 'application/pdf',
          subject: 'جرد المبيعات - $_periodLabel');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر إنشاء PDF: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportText() async {
    final AppController c = AppScope.of(context);
    final List<Sale> rows = _filtered;
    if (rows.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا توجد مبيعات في هذه الفترة')));
      return;
    }
    await shareText(buildSalesReportText(_periodLabel, SalesSummary(rows), c.currency),
        subject: 'جرد المبيعات - $_periodLabel');
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final List<Sale> rows = _filtered;
    final SalesSummary sum = SalesSummary(rows);

    return Scaffold(
      appBar: brandAppBar('المبيعات', subtitle: 'البيع والأرباح'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openNewSale(context, product: _product == 'all' ? null : BlockProduct.byKey(_product)),
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.navyDark,
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text('بيعة جديدة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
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
                _buildSummary(sum, c.currency),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _exporting ? null : _exportPdf,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: _exporting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Icon(Icons.picture_as_pdf_rounded, color: AppColors.orange),
                        label: Text(_exporting ? 'جارِ التجهيز...' : 'جرد PDF'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _exportText,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.navy,
                          backgroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          side: const BorderSide(color: AppColors.navy, width: 1.6),
                          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('نص واتساب'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _chip('all', 'كل الأنواع'),
                      for (final BlockProduct p in BlockProduct.all) _chip(p.key, p.title),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                SectionTitle('البيعات (${rows.length})'),
                if (rows.isEmpty)
                  const AppCard(
                    child: EmptyState(
                      icon: Icons.point_of_sale,
                      message: 'لا توجد مبيعات في هذه الفترة.\nاضغط «بيعة جديدة» لتسجيل أول بيعة.',
                    ),
                  )
                else
                  for (final Sale s in rows)
                    SaleTile(
                      sale: s,
                      onOpen: () => openEditSale(context, s),
                      onEdit: () => openEditSale(context, s),
                      onDelete: () => deleteSaleFlow(context, s),
                      onShare: () => showSaleShareSheet(context, s),
                    ),
              ],
            ),
    );
  }

  Widget _chip(String key, String label) {
    final bool selected = _product == key;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.navy,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.navy,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? AppColors.orange : AppColors.line, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onSelected: (bool _) => setState(() => _product = key),
      ),
    );
  }

  Widget _buildSummary(SalesSummary sum, String fallback) {
    final List<String> profit = moneyLines(sum.profit, fallback);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[AppColors.navyLight, AppColors.navyDark],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x331B3556), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        children: <Widget>[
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
                        Text(
                          p.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatNumber((sum.pieces[p.key] ?? 0).toDouble()),
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Text('قطعة', style: TextStyle(color: Colors.white60, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                if (p != BlockProduct.all.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 12),
          StatLine(
            label: 'مجموع القبض',
            lines: moneyLines(sum.collected, fallback),
            color: AppColors.orange,
            labelColor: Colors.white,
            size: 19,
            bold: true,
          ),
          StatLine(
            label: 'تكلفة البلوك المباع',
            lines: moneyLines(sum.cost, fallback),
            color: Colors.white,
            labelColor: Colors.white70,
          ),
          if (sum.transportOnPlant.isNotEmpty)
            StatLine(
              label: 'أجرة نقل على المكبس',
              lines: moneyLines(sum.transportOnPlant, fallback),
              color: Colors.white,
              labelColor: Colors.white70,
            ),
          if (sum.transportOnCustomer.isNotEmpty)
            StatLine(
              label: 'أجرة نقل على الزبائن (ضمن القبض)',
              lines: moneyLines(sum.transportOnCustomer, fallback),
              color: Colors.white,
              labelColor: Colors.white70,
            ),
          const Divider(color: Colors.white24, height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'صافي الربح',
                    style: TextStyle(color: AppColors.navyDark, fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                MoneyLines(
                  lines: profit,
                  alignment: CrossAxisAlignment.end,
                  style: const TextStyle(color: AppColors.navyDark, fontSize: 21, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
