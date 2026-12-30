import 'package:flutter/material.dart';

import '../core/arabic.dart';
import '../core/format.dart';
import '../data/database.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';
import 'party_screen.dart';

enum _BalanceFilter { all, owesUs, weOwe }

/// الحسابات: كل الأشخاص مع رصيد كل واحد (إلو / عليه).
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  final TextEditingController _search = TextEditingController();
  int _loadedRevision = -1;
  bool _loading = true;
  List<PartyRow> _parties = const <PartyRow>[];
  Map<String, PartyAccount> _accounts = const <String, PartyAccount>{};
  _BalanceFilter _filter = _BalanceFilter.all;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
    final List<PartyRow> parties = await c.database.allParties();
    final List<Entry> all = await c.database.allEntries();
    if (!mounted) return;
    setState(() {
      _parties = parties;
      _accounts = computeAccounts(all);
      _loading = false;
    });
  }

  Future<void> _addParty() async {
    final AppController c = AppScope.read(context);
    final String? name = await showTextPrompt(context, title: 'إضافة اسم', label: 'الاسم', confirmText: 'إضافة');
    if (name == null || cleanName(name).isEmpty) return;
    await c.database.addParty(name);
    c.dataChanged();
  }

  PartyAccount _accountOf(String name) => _accounts[normalizeName(name)] ?? PartyAccount(name);

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final String q = _search.text.trim();
    final BalanceTotals totals = BalanceTotals(_accounts.values);
    final List<PartyRow> list = _parties.where((PartyRow p) {
      if (q.isNotEmpty && !arContains(p.name, q)) return false;
      final PartyAccount a = _accountOf(p.name);
      switch (_filter) {
        case _BalanceFilter.all:
          return true;
        case _BalanceFilter.owesUs:
          return a.owesUs.isNotEmpty;
        case _BalanceFilter.weOwe:
          return a.weOwe.isNotEmpty;
      }
    }).toList();
    if (_filter != _BalanceFilter.all) {
      double size(PartyRow p) {
        final PartyAccount a = _accountOf(p.name);
        return a.balance.values.fold(0, (double s, double v) => s + v.abs());
      }

      list.sort((PartyRow a, PartyRow b) => size(b).compareTo(size(a)));
    }

    return Scaffold(
      appBar: plainAppBar(
        'الحسابات',
        subtitle: 'شو إلو وشو عليه',
        actions: <Widget>[
          IconButton(
            tooltip: 'إضافة اسم',
            onPressed: _addParty,
            icon: const Icon(Icons.person_add_alt_1_rounded, color: AppColors.navy),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _totalBox('إلنا عند الناس', totals.owedToUs, AppColors.inn, c.currency,
                          selected: _filter == _BalanceFilter.owesUs,
                          onTap: () => setState(() => _filter =
                              _filter == _BalanceFilter.owesUs ? _BalanceFilter.all : _BalanceFilter.owesUs)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _totalBox('علينا للناس', totals.weOwe, AppColors.out, c.currency,
                          selected: _filter == _BalanceFilter.weOwe,
                          onTap: () => setState(() => _filter =
                              _filter == _BalanceFilter.weOwe ? _BalanceFilter.all : _BalanceFilter.weOwe)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  decoration: fieldDecoration(label: 'بحث عن اسم', icon: Icons.search_rounded),
                ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  const EmptyState(
                    icon: Icons.people_outline_rounded,
                    message: 'ما في أسماء.\nالأسماء بتنحفظ لحالها أول ما تسجّل عملية.',
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: Border.all(color: AppColors.line),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < list.length; i++) ...<Widget>[
                            if (i > 0) const Divider(height: 1, indent: 66),
                            _tile(list[i]),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _totalBox(String title, Map<String, double> m, Color color, String fb,
      {required bool selected, required VoidCallback onTap}) {
    return AppCard(
      onTap: onTap,
      color: selected ? color.withAlpha(22) : null,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(title, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
              if (selected) Icon(Icons.filter_alt_rounded, size: 16, color: color),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MoneyLines(
              lines: moneyLines(m, fb),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(PartyRow p) {
    final PartyAccount a = _accountOf(p.name);
    final List<MapEntry<String, double>> bal =
        a.balance.entries.where((MapEntry<String, double> e) => e.value.abs() > 0.005).toList();
    final String initial = p.name.trim().isEmpty ? '?' : p.name.trim().characters.first;
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (BuildContext _) => PartyScreen(name: p.name)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.navy.withAlpha(20),
                child: Text(initial,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.navy)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(
                      p.count == 0
                          ? 'ما في عمليات'
                          : '${p.count} عملية${p.lastAt == null ? '' : ' • آخر شي ${formatDate(p.lastAt!)}'}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (bal.isEmpty)
                    const Text('مسدّد', style: TextStyle(fontSize: 14, color: AppColors.muted, fontWeight: FontWeight.w600))
                  else
                    for (final MapEntry<String, double> e in bal)
                      Text(
                        balanceText(e.value, e.key),
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: balanceColor(e.value)),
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
