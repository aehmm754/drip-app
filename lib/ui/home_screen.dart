import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'actions.dart';
import 'common.dart';
import 'entry_tile.dart';
import 'settings_screen.dart';

/// الرئيسية: زر المايك، أزرار سريعة، ملخص الشهر، وآخر العمليات.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenLedger, required this.onOpenAccounts, this.onSearch});

  final VoidCallback onOpenLedger;
  final VoidCallback onOpenAccounts;
  final VoidCallback? onSearch;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _loadedRevision = -1;
  bool _loading = true;
  PeriodSummary _month = PeriodSummary(const <Entry>[]);
  BalanceTotals _balances = BalanceTotals(const <PartyAccount>[]);
  Map<String, double> _stock = const <String, double>{};
  List<Entry> _recent = const <Entry>[];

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
    final List<Entry> all = await c.database.allEntries();
    final DateTime now = DateTime.now();
    final DateTime from = DateTime(now.year, now.month);
    final DateTime to = DateTime(now.year, now.month + 1);
    final List<Entry> month = all.where((Entry e) => !e.at.isBefore(from) && e.at.isBefore(to)).toList();
    if (!mounted) return;
    setState(() {
      _month = PeriodSummary(month);
      _balances = BalanceTotals(computeAccounts(all).values);
      _stock = computeStock(all);
      _recent = all.take(8).toList();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final double top = MediaQuery.of(context).padding.top;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top + 10, 16, 24),
        children: <Widget>[
          _buildHeader(),
          const SizedBox(height: 14),
          _buildVoiceCard(),
          const SizedBox(height: 14),
          _buildQuickActions(),
          if (!_loading) ...<Widget>[
            const SizedBox(height: 14),
            _buildMonthCard(c.currency),
            const SizedBox(height: 12),
            _buildBalances(c.currency),
            if (_stock.values.any((double v) => v != 0)) ...<Widget>[
              const SizedBox(height: 12),
              _buildStock(),
            ],
            SectionHeader(
              'آخر العمليات',
              trailing: TextButton(
                onPressed: widget.onOpenLedger,
                child: const Text('عرض الكل', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            if (_recent.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.receipt_long_rounded,
                  message: 'لسا ما في عمليات.\nاضغط المايك واحكي، أو اختار نوع العملية من الأزرار.',
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.line),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < _recent.length; i++) ...<Widget>[
                        if (i > 0) const Divider(height: 1, indent: 68),
                        EntryTile(
                          entry: _recent[i],
                          showDate: true,
                          onTap: () => openEntryForm(context, editing: _recent[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/icon/app_icon.png', width: 44, height: 44),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'مكبس الصحن',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.navy, height: 1.2),
              ),
              Text('دفتر المكبس', style: TextStyle(fontSize: 13, color: AppColors.muted)),
            ],
          ),
        ),
        IconButton(
          tooltip: 'بحث',
          onPressed: widget.onSearch ?? widget.onOpenLedger,
          icon: const Icon(Icons.search_rounded, color: AppColors.navy),
        ),
        IconButton(
          tooltip: 'الإعدادات',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (BuildContext _) => const SettingsScreen()),
          ),
          icon: const Icon(Icons.settings_outlined, color: AppColors.navy),
        ),
      ],
    );
  }

  Widget _buildVoiceCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Row(
        children: <Widget>[
          Material(
            color: AppColors.orange,
            shape: const CircleBorder(),
            elevation: 2,
            shadowColor: AppColors.orange.withAlpha(120),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => startVoiceEntry(context),
              child: const SizedBox(
                width: 78,
                height: 78,
                child: Icon(Icons.mic_rounded, color: Colors.white, size: 40),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'سجّل بصوتك',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                const Text(
                  'اضغط واحكي: «سلّمت أبو خالد مليون ونص حق بحص»',
                  style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.45),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => startVoiceEntry(context, typing: true),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.keyboard_rounded, size: 18),
                    label: const Text('أو اكتبها بجملة', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final EntryType t in EntryType.values)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => openEntryForm(context, type: t),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: t.color.withAlpha(28),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(t.icon, color: t.color, size: 27),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.text, height: 1.2),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _stat(String label, Map<String, double> m, Color color, String fb) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MoneyLines(
              lines: moneyLines(m, fb),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthCard(String fb) {
    final DateTime now = DateTime.now();
    final PeriodSummary s = _month;
    return AppCard(
      onTap: widget.onOpenLedger,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'هذا الشهر — ${monthTitle(now)}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.navy),
              ),
              const Spacer(),
              Text('${s.entries.length} عملية', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _stat('المقبوض', s.cashIn, AppColors.inn, fb),
              _stat('المدفوع', s.cashOut, AppColors.out, fb),
              _stat('الصافي', s.net, AppColors.navy, fb),
            ],
          ),
          const Divider(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _stat('المصاريف', s.expenses, AppColors.text, fb),
              _stat('المبيعات', s.salesValue, AppColors.sale, fb),
              _stat('ربح المبيعات', s.salesProfit, AppColors.inn, fb),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBalances(String fb) {
    Widget box(String title, Map<String, double> m, Color color, IconData icon) {
      return Expanded(
        child: AppCard(
          onTap: widget.onOpenAccounts,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: MoneyLines(
                        lines: moneyLines(m, fb),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        box('إلنا عند الناس', _balances.owedToUs, AppColors.inn, Icons.call_received_rounded),
        const SizedBox(width: 10),
        box('علينا للناس', _balances.weOwe, AppColors.out, Icons.call_made_rounded),
      ],
    );
  }

  Widget _buildStock() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('المخزون (الإنتاج − المبيع)',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final BlockProduct p in BlockProduct.all)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(p.title, style: TextStyle(fontSize: 13, color: p.color, fontWeight: FontWeight.w700)),
                      Text(
                        formatQty(_stock[p.key] ?? 0),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: (_stock[p.key] ?? 0) < 0 ? AppColors.danger : AppColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
