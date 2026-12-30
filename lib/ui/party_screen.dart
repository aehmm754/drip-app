import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/share.dart';
import '../data/models.dart';
import '../export/reports.dart';
import '../export/texts.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'actions.dart';
import 'common.dart';
import 'dialogs.dart';
import 'entry_tile.dart';

/// كشف حساب شخص: الرصيد، أزرار سريعة باسمه، وكل العمليات معه.
class PartyScreen extends StatefulWidget {
  const PartyScreen({super.key, required this.name});

  final String name;

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  late String _name;
  int _loadedRevision = -1;
  bool _loading = true;
  List<Entry> _entries = const <Entry>[];
  PartyAccount _account = PartyAccount('');

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _account = PartyAccount(_name);
  }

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
    final List<Entry> list = await c.database.partyEntries(_name);
    if (!mounted) return;
    final PartyAccount acc = PartyAccount(_name);
    for (final Entry e in list) {
      acc.add(e);
    }
    setState(() {
      _entries = list;
      _account = acc;
      _loading = false;
    });
  }

  /// الرصيد بعد كل عملية (من الأقدم للأحدث).
  Map<int, String> _runningNotes() {
    final Map<int, String> notes = <int, String>{};
    final Map<String, double> running = <String, double>{};
    for (int i = _entries.length - 1; i >= 0; i--) {
      final Entry e = _entries[i];
      if (e.balanceEffect == 0) continue;
      addAmount(running, e.currency, e.balanceEffect);
      notes[i] = 'الرصيد: ${balanceText(running[e.currency] ?? 0, e.currency)}';
    }
    return notes;
  }

  Future<void> _rename() async {
    final AppController c = AppScope.read(context);
    final String? newName = await showTextPrompt(context, title: 'تعديل الاسم', initial: _name);
    if (newName == null || cleanName(newName).isEmpty || cleanName(newName) == _name) return;
    await c.database.renameParty(_name, newName);
    setState(() => _name = cleanName(newName));
    c.dataChanged();
  }

  Future<void> _deleteName() async {
    final AppController c = AppScope.read(context);
    final NavigatorState nav = Navigator.of(context);
    if (_entries.isNotEmpty) {
      showSnack(context, 'ما فيك تحذف اسم إلو عمليات. احذف عملياته أول أو عدّل الاسم.');
      return;
    }
    final bool ok = await showConfirmDialog(
      context,
      title: 'حذف الاسم',
      message: 'حذف "$_name" من قائمة الأسماء؟',
      confirmText: 'حذف',
      destructive: true,
    );
    if (!ok) return;
    await c.database.deleteParty(_name);
    c.dataChanged();
    nav.pop();
  }

  Future<void> _share(bool pdf) async {
    final AppController c = AppScope.read(context);
    try {
      if (pdf) {
        final bytes = await buildPartyStatementPdf(account: _account, entries: _entries, fallbackCurrency: c.currency);
        await shareBytesAsFile(bytes, 'makbas_account.pdf', 'application/pdf', subject: 'كشف حساب $_name');
      } else {
        await shareText(buildPartyText(_account, _entries, c.currency), subject: 'كشف حساب $_name');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'تعذرت المشاركة: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final Map<int, String> notes = _runningNotes();
    return Scaffold(
      appBar: plainAppBar(
        _name,
        subtitle: 'كشف حساب',
        actions: <Widget>[
          IconButton(tooltip: 'كشف PDF', onPressed: () => _share(true), icon: const Icon(Icons.picture_as_pdf_outlined)),
          IconButton(tooltip: 'نص واتساب', onPressed: () => _share(false), icon: const Icon(Icons.chat_outlined)),
          PopupMenuButton<String>(
            onSelected: (String v) {
              if (v == 'rename') _rename();
              if (v == 'delete') _deleteName();
            },
            itemBuilder: (BuildContext _) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'rename', child: Text('تعديل الاسم')),
              PopupMenuItem<String>(value: 'delete', child: Text('حذف الاسم', style: TextStyle(color: AppColors.danger))),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: <Widget>[
                _buildBalanceCard(c.currency),
                const SizedBox(height: 12),
                _buildQuickButtons(),
                SectionHeader('العمليات (${_entries.length})'),
                if (_entries.isEmpty)
                  const AppCard(child: EmptyState(icon: Icons.receipt_long_rounded, message: 'ما في عمليات مع هالشخص.'))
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
                          for (int i = 0; i < _entries.length; i++) ...<Widget>[
                            if (i > 0) const Divider(height: 1, indent: 68),
                            EntryTile(
                              entry: _entries[i],
                              showDate: true,
                              trailingNote: notes[i],
                              onTap: () => openEntryForm(context, editing: _entries[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildBalanceCard(String fb) {
    final List<MapEntry<String, double>> bal =
        _account.balance.entries.where((MapEntry<String, double> e) => e.value.abs() > 0.005).toList();
    Widget row(String label, Map<String, double> m) {
      if (isZeroMap(m)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5, color: AppColors.muted))),
            Text(moneyLines(m, fb).join(' + '), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('الرصيد', style: TextStyle(fontSize: 13, color: AppColors.muted)),
          if (bal.isEmpty)
            const Text('مسدّد — ما إلو ولا عليه',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.muted))
          else
            for (final MapEntry<String, double> e in bal)
              Text(
                balanceText(e.value, e.key),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: balanceColor(e.value)),
              ),
          if (bal.isNotEmpty)
            Text(
              bal.first.value > 0 ? 'يعني إنت لازم تدفعلو' : 'يعني هو لازم يدفعلك',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          const Divider(height: 20),
          row('سلّمتو', _account.paidTo),
          row('قبضت منو', _account.receivedFrom),
          row('بضاعة منو', _account.goodsFrom),
          row('مبيعات إلو', _account.salesTo),
        ],
      ),
    );
  }

  Widget _buildQuickButtons() {
    const List<EntryType> types = <EntryType>[EntryType.pay, EntryType.collect, EntryType.goods, EntryType.sale];
    return Row(
      children: <Widget>[
        for (final EntryType t in types)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Material(
                color: t.color.withAlpha(22),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => openEntryForm(context, type: t, party: _name),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: <Widget>[
                        Icon(t.icon, color: t.color),
                        const SizedBox(height: 2),
                        Text(
                          t.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: t.color),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
