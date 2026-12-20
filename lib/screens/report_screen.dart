import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/actions.dart';
import '../utils/format.dart';
import '../utils/report_export.dart';
import '../utils/report_pdf.dart';
import '../utils/share_helpers.dart';
import '../widgets/common.dart';
import '../widgets/date_time_picker.dart';
import '../widgets/payment_tile.dart';

enum _PeriodMode { month, range, all }

/// الجرد: ملخص مالي + فلاتر + سجل تفصيلي + تصدير.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.initialPerson, this.initialAll = false});

  /// عند فتح الشاشة من قائمة الأسماء: اسم الشخص المطلوب.
  final String? initialPerson;

  /// عرض كل الفترات بدل الشهر الحالي.
  final bool initialAll;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  _PeriodMode _mode = _PeriodMode.month;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _rangeFrom;
  DateTime? _rangeTo;

  String _category = 'all';
  final TextEditingController _personCtrl = TextEditingController();
  bool _personExact = false;

  List<Payment> _items = const <Payment>[];
  bool _loading = true;
  bool _exporting = false;
  int _loadedRevision = -1;

  @override
  void initState() {
    super.initState();
    final String? person = widget.initialPerson;
    if (person != null && person.isNotEmpty) {
      _personCtrl.text = person;
      _personExact = true;
    }
    if (widget.initialAll) {
      _mode = _PeriodMode.all;
    }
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

  @override
  void dispose() {
    _personCtrl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ البيانات

  (DateTime, DateTime) _currentRange() {
    if (_mode == _PeriodMode.month) {
      return (
        DateTime(_month.year, _month.month),
        DateTime(_month.year, _month.month + 1),
      );
    }
    if (_mode == _PeriodMode.range) {
      final DateTime f = _rangeFrom ?? DateTime(_month.year, _month.month);
      final DateTime t = _rangeTo ?? f;
      return (
        DateTime(f.year, f.month, f.day),
        DateTime(t.year, t.month, t.day + 1),
      );
    }
    return (DateTime(2000), DateTime(2200));
  }

  Future<void> _reload(AppController c) async {
    final (DateTime, DateTime) range = _currentRange();
    final List<Payment> rows = await c.database.paymentsBetween(range.$1, range.$2);
    if (!mounted) return;
    setState(() {
      _items = rows;
      _loading = false;
    });
  }

  bool _matchesPerson(Payment p) {
    final String q = normalizeName(_personCtrl.text);
    if (q.isEmpty) return true;
    final String n = normalizeName(p.name);
    return _personExact ? n == q : n.contains(q);
  }

  List<Payment> _filtered() {
    return _items
        .where((Payment p) => (_category == 'all' || p.category == _category) && _matchesPerson(p))
        .toList();
  }

  List<String> _personSuggestions() {
    final String q = normalizeName(_personCtrl.text);
    if (q.isEmpty || _personExact) return const <String>[];
    final Map<String, int> counts = <String, int>{};
    for (final Payment p in _items) {
      if (normalizeName(p.name).contains(q)) {
        counts[p.name] = (counts[p.name] ?? 0) + 1;
      }
    }
    final List<String> names = counts.keys.toList();
    names.sort((String a, String b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    return names.take(8).toList();
  }

  // -------------------------------------------------------------------- الفترة

  String _periodTitle() {
    if (_mode == _PeriodMode.month) return monthTitle(_month);
    if (_mode == _PeriodMode.range) {
      final DateTime f = _rangeFrom ?? DateTime(_month.year, _month.month);
      final DateTime t = _rangeTo ?? f;
      return 'من ${formatDate(f)} إلى ${formatDate(t)}';
    }
    return 'كل الفترات';
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
    _reload(AppScope.of(context));
  }

  void _resetToCurrentMonth() {
    final DateTime now = DateTime.now();
    setState(() {
      _mode = _PeriodMode.month;
      _month = DateTime(now.year, now.month);
    });
    _reload(AppScope.of(context));
  }

  Future<void> _openRangeDialog() async {
    final _RangeChoice? choice = await showDialog<_RangeChoice>(
      context: context,
      builder: (BuildContext ctx) {
        return _RangeDialog(
          initialFrom: _rangeFrom ?? DateTime(_month.year, _month.month, 1),
          initialTo: _rangeTo ?? DateTime.now(),
        );
      },
    );
    if (choice == null || !mounted) return;
    setState(() {
      if (choice.all) {
        _mode = _PeriodMode.all;
      } else {
        _mode = _PeriodMode.range;
        _rangeFrom = choice.from;
        _rangeTo = choice.to;
      }
    });
    _reload(AppScope.of(context));
  }

  // ------------------------------------------------------------------- التصدير

  String? _filterLabel() {
    final List<String> parts = <String>[];
    if (_category != 'all') {
      parts.add('القسم: ${PaymentCategory.byKey(_category).shortTitle}');
    }
    final String person = _personCtrl.text.trim();
    if (person.isNotEmpty) {
      parts.add('الشخص: $person');
    }
    return parts.isEmpty ? null : parts.join(' | ');
  }

  ReportSnapshot _snapshot(AppController c, List<Payment> rows) {
    final Map<String, Map<String, double>> byCat = <String, Map<String, double>>{};
    final Map<String, double> grand = <String, double>{};
    for (final Payment p in _items) {
      addAmount(byCat.putIfAbsent(p.category, () => <String, double>{}), p.currency, p.amount);
      addAmount(grand, p.currency, p.amount);
    }
    final Map<String, double> filteredTotals = <String, double>{};
    for (final Payment p in rows) {
      addAmount(filteredTotals, p.currency, p.amount);
    }
    return ReportSnapshot(
      periodLabel: _periodTitle(),
      filterLabel: _filterLabel(),
      categoryTotals: byCat,
      grandTotals: grand,
      filteredTotals: filteredTotals,
      rows: rows,
      fallbackCurrency: c.currency,
    );
  }

  String _fileSuffix() {
    if (_mode == _PeriodMode.month) return '${_month.year}-${two(_month.month)}';
    if (_mode == _PeriodMode.range) {
      final DateTime f = _rangeFrom ?? _month;
      final DateTime t = _rangeTo ?? f;
      return '${f.year}-${two(f.month)}-${two(f.day)}_${t.year}-${two(t.month)}-${two(t.day)}';
    }
    return 'all';
  }

  Future<void> _exportText() async {
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    if (_items.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('لا توجد دفعات لتصديرها في هذه الفترة')));
      return;
    }
    try {
      final ReportSnapshot snap = _snapshot(c, _filtered());
      await shareText(buildReportText(snap), subject: 'كشف الجرد - ${snap.periodLabel}');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذرت المشاركة: $e')));
    }
  }

  Future<void> _exportPdf() async {
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    if (_items.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('لا توجد دفعات لتصديرها في هذه الفترة')));
      return;
    }
    setState(() => _exporting = true);
    try {
      final ReportSnapshot snap = _snapshot(c, _filtered());
      final bytes = await buildReportPdf(snap);
      await shareBytesAsFile(
        bytes,
        'makbas_alsahn_report_${_fileSuffix()}.pdf',
        'application/pdf',
        subject: 'كشف الجرد - ${snap.periodLabel}',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر إنشاء ملف PDF: $e')));
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  // ------------------------------------------------------------------- الواجهة

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final List<Payment> rows = _filtered();
    final String? person = widget.initialPerson;

    return Scaffold(
      appBar: brandAppBar(
        person != null ? 'دفعات $person' : 'الجرد',
        actions: <Widget>[
          IconButton(
            tooltip: 'مشاركة كنص (واتساب)',
            onPressed: _exporting ? null : _exportText,
            icon: const Icon(Icons.share),
          ),
          IconButton(
            tooltip: 'تصدير PDF',
            onPressed: _exporting ? null : _exportPdf,
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : const Icon(Icons.picture_as_pdf),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: <Widget>[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _buildPeriodBar(),
                        const SizedBox(height: 12),
                        _buildSummary(c),
                        const SizedBox(height: 12),
                        _buildExportButtons(),
                        const SizedBox(height: 14),
                        _buildFilters(),
                        const SizedBox(height: 8),
                        _buildResultsHeader(rows, c),
                      ],
                    ),
                  ),
                ),
                if (rows.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                      child: AppCard(
                        child: EmptyState(
                          icon: Icons.search_off,
                          message: 'لا توجد دفعات مطابقة في هذه الفترة.',
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext ctx, int i) {
                          final Payment p = rows[i];
                          return PaymentTile(
                            payment: p,
                            onEdit: () => openEditPayment(context, p),
                            onDelete: () => deletePaymentFlow(context, p),
                          );
                        },
                        childCount: rows.length,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildPeriodBar() {
    final bool monthMode = _mode == _PeriodMode.month;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: 'الشهر السابق',
            onPressed: monthMode ? () => _shiftMonth(-1) : null,
            icon: const DirectionalIcon(Icons.chevron_right),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _openRangeDialog,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _periodTitle(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const Text(
                      'اضغط لاختيار فترة محددة',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'الشهر التالي',
            onPressed: monthMode ? () => _shiftMonth(1) : null,
            icon: const DirectionalIcon(Icons.chevron_left),
          ),
          if (!monthMode)
            IconButton(
              tooltip: 'العودة للشهر الحالي',
              onPressed: _resetToCurrentMonth,
              icon: const Icon(Icons.close),
            ),
        ],
      ),
    );
  }

  Widget _buildSummary(AppController c) {
    final Map<String, Map<String, double>> byCat = <String, Map<String, double>>{};
    final Map<String, double> grand = <String, double>{};
    for (final Payment p in _items) {
      addAmount(byCat.putIfAbsent(p.category, () => <String, double>{}), p.currency, p.amount);
      addAmount(grand, p.currency, p.amount);
    }

    Widget tile(PaymentCategory cat) {
      final bool selected = _category == cat.key;
      final Map<String, double> totals = byCat[cat.key] ?? <String, double>{};
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _category = selected ? 'all' : cat.key),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected ? Colors.white.withAlpha(40) : Colors.white.withAlpha(16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.orange : Colors.white.withAlpha(30),
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(color: cat.color, borderRadius: BorderRadius.circular(8)),
                      child: Icon(cat.icon, size: 16, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cat.shortTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                MoneyLines(
                  lines: moneyLines(totals, c.currency),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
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
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: <Widget>[
                Icon(Icons.touch_app_outlined, size: 16, color: Colors.white60),
                SizedBox(width: 6),
                Text(
                  'اضغط على قسم لعرض دفعاته فقط',
                  style: TextStyle(fontSize: 12.5, color: Colors.white60),
                ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              tile(PaymentCategory.labor),
              const SizedBox(width: 10),
              tile(PaymentCategory.cement),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              tile(PaymentCategory.gravel),
              const SizedBox(width: 10),
              tile(PaymentCategory.diesel),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                const Text(
                  'المجموع الكلي',
                  style: TextStyle(
                    color: AppColors.navyDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: MoneyLines(
                      lines: moneyLines(grand, c.currency),
                      alignment: CrossAxisAlignment.end,
                      style: const TextStyle(
                        color: AppColors.navyDark,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportButtons() {
    return Row(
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
            label: Text(_exporting ? 'جارِ التجهيز...' : 'كشف PDF'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _exporting ? null : _exportText,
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
    );
  }

  Widget _catChip(String key, String label, Color color) {
    final bool selected = _category == key;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.text,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: color,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? color : AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onSelected: (bool _) => setState(() => _category = key),
      ),
    );
  }

  Widget _buildFilters() {
    final List<String> suggestions = _personSuggestions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _catChip('all', 'الكل', AppColors.navy),
              for (final PaymentCategory cat in PaymentCategory.all)
                _catChip(cat.key, cat.shortTitle, cat.color),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _personCtrl,
          onChanged: (String _) => setState(() => _personExact = false),
          style: const TextStyle(fontSize: 17),
          decoration: fieldDecoration(
            label: 'بحث باسم شخص (كم استلم خلال الفترة؟)',
            icon: Icons.search,
          ).copyWith(
            suffixIcon: _personCtrl.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _personCtrl.clear();
                      _personExact = false;
                    }),
                  ),
          ),
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String name in suggestions)
                  ActionChip(
                    avatar: const Icon(Icons.person_outline, size: 18),
                    label: Text(name, style: const TextStyle(fontSize: 15)),
                    onPressed: () => setState(() {
                      _personCtrl.text = name;
                      _personCtrl.selection = TextSelection.collapsed(offset: name.length);
                      _personExact = true;
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildResultsHeader(List<Payment> rows, AppController c) {
    final bool filtered = _category != 'all' || _personCtrl.text.trim().isNotEmpty;
    final Map<String, double> totals = <String, double>{};
    for (final Payment p in rows) {
      addAmount(totals, p.currency, p.amount);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionTitle('السجل التفصيلي (${rows.length} دفعة)'),
        if (filtered)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.orangeSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.orange, width: 1.4),
            ),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'مجموع النتائج المعروضة',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                MoneyLines(
                  lines: moneyLines(totals, c.currency),
                  alignment: CrossAxisAlignment.end,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------- اختيار فترة محددة

class _RangeChoice {
  const _RangeChoice.range(this.from, this.to) : all = false;
  const _RangeChoice.all()
      : from = null,
        to = null,
        all = true;

  final DateTime? from;
  final DateTime? to;
  final bool all;
}

class _RangeDialog extends StatefulWidget {
  const _RangeDialog({required this.initialFrom, required this.initialTo});

  final DateTime initialFrom;
  final DateTime initialTo;

  @override
  State<_RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<_RangeDialog> {
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    _from = widget.initialFrom;
    _to = widget.initialTo;
  }

  Future<void> _pick(bool isFrom) async {
    final DateTime? d = await showAppDateTimePicker(
      context,
      initial: isFrom ? _from : _to,
      withTime: false,
      title: isFrom ? 'من تاريخ' : 'إلى تاريخ',
    );
    if (d == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = d;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  Widget _dateButton(String label, DateTime date, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        foregroundColor: AppColors.text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 15, color: AppColors.muted)),
          const Spacer(),
          Text(
            formatDate(date),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.calendar_month, size: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('فترة محددة', style: TextStyle(fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _dateButton('من', _from, () => _pick(true)),
          const SizedBox(height: 10),
          _dateButton('إلى', _to, () => _pick(false)),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(const _RangeChoice.all()),
          child: const Text('كل الفترات'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(_RangeChoice.range(_from, _to)),
          child: const Text('تطبيق'),
        ),
      ],
    );
  }
}
