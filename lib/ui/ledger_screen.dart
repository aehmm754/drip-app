import 'package:flutter/material.dart';

import '../core/arabic.dart';
import '../core/format.dart';
import '../core/share.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../export/reports.dart';
import '../export/texts.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'actions.dart';
import 'common.dart';
import 'dialogs.dart';
import 'entry_tile.dart';

/// السجل: كل العمليات مع بحث وفلترة وتجميع بالأيام، ومنه الجرد (PDF / واتساب).
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});

  @override
  State<LedgerScreen> createState() => LedgerScreenState();
}

class LedgerScreenState extends State<LedgerScreen> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _allTime = false;
  EntryType? _type;
  String? _category;
  List<Entry> _all = const <Entry>[];
  bool _loading = true;
  bool _exporting = false;
  int _loadedRevision = -1;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// يفتح البحث (من زر البحث بالرئيسية).
  void focusSearch() {
    _searchFocus.requestFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppController c = AppScope.of(context);
    if (c.revision != _loadedRevision) {
      _loadedRevision = c.revision;
      _reload(c);
    }
  }

  Future<void> _reload(AppController c) async {
    final List<Entry> rows = await c.database.allEntries();
    if (!mounted) return;
    setState(() {
      _all = rows;
      _loading = false;
    });
  }

  bool get _searching => _search.text.trim().isNotEmpty;

  /// البحث بيدوّر بكل الأشهر، مشان تلاقي العمليات القديمة بسهولة.
  String get _periodLabel => _allTime || _searching ? 'كل الوقت' : monthTitle(_month);

  List<Entry> get _items {
    if (_allTime || _searching) return _all;
    final DateTime from = DateTime(_month.year, _month.month);
    final DateTime to = DateTime(_month.year, _month.month + 1);
    return _all.where((Entry e) => !e.at.isBefore(from) && e.at.isBefore(to)).toList();
  }

  List<Entry> get _filtered {
    final String q = arNorm(_search.text);
    return _items.where((Entry e) {
      if (_type != null && e.type != _type) return false;
      if (_category != null && e.category != _category) return false;
      if (q.isEmpty) return true;
      final String hay = arNorm(<String>[
        e.party ?? '',
        e.details ?? '',
        e.type.title,
        if (e.category != null) ExpenseCategory.byKey(e.category).title,
        if (e.product != null) BlockProduct.byKey(e.product).title,
        formatNumber(e.value),
        e.value.toStringAsFixed(0),
        formatDate(e.at),
      ].join(' '));
      return q.split(' ').every(hay.contains);
    }).toList();
  }

  String? get _filterLabel {
    final List<String> parts = <String>[];
    if (_type != null) parts.add(_type!.title);
    if (_category != null) parts.add(ExpenseCategory.byKey(_category).title);
    if (_search.text.trim().isNotEmpty) parts.add('بحث: ${_search.text.trim()}');
    return parts.isEmpty ? null : parts.join(' • ');
  }

  Future<void> _export(bool pdf) async {
    final List<Entry> rows = _filtered;
    if (rows.isEmpty) {
      showSnack(context, 'ما في عمليات بهالفترة');
      return;
    }
    final AppController c = AppScope.read(context);
    setState(() => _exporting = true);
    try {
      if (pdf) {
        final List<Entry> all = _all;
        final bytes = await buildPeriodReportPdf(
          periodLabel: _periodLabel,
          filterLabel: _filterLabel,
          entries: rows,
          accounts: computeAccounts(all).values.where((PartyAccount a) => !a.isSettled).toList(),
          fallbackCurrency: c.currency,
        );
        final String suffix = _allTime ? 'all' : '${_month.year}-${two(_month.month)}';
        await shareBytesAsFile(bytes, 'makbas_report_$suffix.pdf', 'application/pdf',
            subject: 'جرد مكبس الصحن - $_periodLabel');
      } else {
        await shareText(
          buildPeriodText(
            periodLabel: _periodLabel,
            filterLabel: _filterLabel,
            s: PeriodSummary(rows),
            fallback: c.currency,
          ),
          subject: 'جرد مكبس الصحن - $_periodLabel',
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر التصدير: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showExportSheet() async {
    final bool? pdf = await showModalBottomSheet<bool>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('جرد $_periodLabel',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy)),
            if (_filterLabel != null)
              Text(_filterLabel!, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 6),
            ListTile(
              leading: const TypeAvatar(color: AppColors.out, icon: Icons.picture_as_pdf_rounded),
              title: const Text('كشف PDF', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('جداول كاملة، مجاميع، أرصدة، وتوقيع'),
              onTap: () => Navigator.of(ctx).pop(true),
            ),
            ListTile(
              leading: const TypeAvatar(color: AppColors.inn, icon: Icons.chat_rounded),
              title: const Text('نص واتساب', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('ملخص وتفاصيل كرسالة'),
              onTap: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (pdf != null) await _export(pdf);
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final List<Entry> rows = _filtered;
    final PeriodSummary sum = PeriodSummary(rows);

    return Scaffold(
      appBar: plainAppBar(
        'السجل',
        subtitle: 'كل العمليات',
        actions: <Widget>[
          _exporting
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              : TextButton.icon(
                  onPressed: _showExportSheet,
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('جرد', style: TextStyle(fontWeight: FontWeight.w700)),
                  style: TextButton.styleFrom(foregroundColor: AppColors.navy),
                ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'سجّل بصوتك',
        onPressed: () => startVoiceEntry(context),
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        child: const Icon(Icons.mic_rounded, size: 30),
      ),
      body: Column(
        children: <Widget>[
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              children: <Widget>[
                TextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  decoration: fieldDecoration(
                    label: 'بحث بالاسم أو التفاصيل أو المبلغ',
                    icon: Icons.search_rounded,
                    suffix: _search.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => _search.clear(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.travel_explore_rounded, size: 18, color: AppColors.muted),
                        SizedBox(width: 6),
                        Text('عم دوّر بكل الأشهر', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                      ],
                    ),
                  )
                else
                  PeriodBar(
                    month: _month,
                    allTime: _allTime,
                    onMonth: (DateTime m) => setState(() => _month = m),
                    onAllTime: (bool v) => setState(() => _allTime = v),
                  ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoicePill(
                          label: 'الكل',
                          selected: _type == null,
                          onTap: () => setState(() {
                            _type = null;
                            _category = null;
                          }),
                        ),
                      ),
                      for (final EntryType t in EntryType.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoicePill(
                            label: t.title,
                            selected: _type == t,
                            color: t.color,
                            onTap: () => setState(() {
                              _type = _type == t ? null : t;
                              _category = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_type == EntryType.pay || _type == EntryType.goods) ...<Widget>[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final ExpenseCategory cat in ExpenseCategory.all)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoicePill(
                              label: cat.title,
                              selected: _category == cat.key,
                              color: cat.color,
                              onTap: () => setState(() => _category = _category == cat.key ? null : cat.key),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                    ? ListView(
                        children: const <Widget>[
                          EmptyState(
                            icon: Icons.search_off_rounded,
                            message: 'ما في عمليات بهالفترة أو بهالبحث.',
                          ),
                        ],
                      )
                    : _buildList(rows, sum, c.currency),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Entry> rows, PeriodSummary sum, String fb) {
    final List<Object> items = <Object>[sum];
    DateTime? day;
    for (final Entry e in rows) {
      final DateTime d = dayStart(e.at);
      if (day == null || d != day) {
        items.add(d);
        day = d;
      }
      items.add(e);
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int i) {
        final Object it = items[i];
        if (it is PeriodSummary) return _summaryStrip(it, fb);
        if (it is DateTime) {
          final int count = rows.where((Entry e) => dayStart(e.at) == it).length;
          return DayHeader(day: it, trailing: '$count عملية');
        }
        final Entry e = it as Entry;
        final bool nextIsEntry = i + 1 < items.length && items[i + 1] is Entry;
        return Column(
          children: <Widget>[
            EntryTile(entry: e, onTap: () => openEntryForm(context, editing: e)),
            if (nextIsEntry) const Divider(height: 1, indent: 68),
          ],
        );
      },
    );
  }

  Widget _summaryStrip(PeriodSummary s, String fb) {
    Widget cell(String label, Map<String, double> m, Color color) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: MoneyLines(
                lines: moneyLines(m, fb),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
              ),
            ),
          ],
        ),
      );
    }

    final bool salesOnly = _type == EntryType.sale;
    final bool productionOnly = _type == EntryType.production;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: productionOnly
          ? Row(
              children: <Widget>[
                for (final BlockProduct p in BlockProduct.all)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(p.title, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        Text(formatQty(s.produced[p.key] ?? 0),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.production)),
                      ],
                    ),
                  ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: salesOnly
                  ? <Widget>[
                      cell('المبيعات', s.salesValue, AppColors.sale),
                      cell('المقبوض', s.cashIn, AppColors.inn),
                      cell('الربح', s.salesProfit, AppColors.inn),
                    ]
                  : <Widget>[
                      cell('المقبوض', s.cashIn, AppColors.inn),
                      cell('المدفوع', s.cashOut, AppColors.out),
                      cell('المصاريف', s.expenses, AppColors.text),
                    ],
            ),
    );
  }
}
