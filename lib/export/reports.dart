import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../theme.dart';
import 'pdf_engine.dart';

// ----------------------------------------------------------------- مساعدات

String _partyOf(Entry e) {
  final String p = (e.party ?? '').trim();
  if (p.isNotEmpty) return p;
  return e.type == EntryType.sale ? 'زبون نقدي' : '—';
}

/// وصف العملية في الجداول.
String describeEntry(Entry e) {
  final String details = (e.details ?? '').trim();
  final List<String> parts = <String>[];
  switch (e.type) {
    case EntryType.pay:
      if (e.category != null) parts.add(ExpenseCategory.byKey(e.category).title);
      if (e.settles) parts.add('دفعة من الحساب');
      break;
    case EntryType.collect:
      parts.add(e.settles ? 'دفعة على الحساب' : 'إيراد');
      break;
    case EntryType.goods:
      {
        final String cat = e.category == null ? 'بضاعة' : ExpenseCategory.byKey(e.category).title;
        final String qty = e.quantity == null ? '' : '${formatQty(e.quantity!)} ${e.unit ?? ''}'.trim();
        parts.add(qty.isEmpty ? cat : '$cat — $qty');
      }
      break;
    case EntryType.sale:
      parts.add('${BlockProduct.byKey(e.product).title}: ${formatQty(e.pieces)} × ${formatNumber(e.unitPrice ?? 0)}');
      if (e.transportTotal > 0) {
        parts.add('نقل ${e.trips ?? 0} نقلة ${e.transportOnCustomer ? '(على الزبون)' : '(على المكبس)'}');
      }
      break;
    case EntryType.production:
      parts.add('${BlockProduct.byKey(e.product).title}: ${formatQty(e.pieces)} قطعة');
      break;
  }
  if (details.isNotEmpty) parts.add(details);
  return parts.join('\n');
}

Future<void> _simpleTable(
  PdfPages pages, {
  required String title,
  required Color color,
  required String trailing,
  required List<double> cols,
  required List<String> titles,
  required List<List<TextPainter>> rows,
  List<String>? totalLines,
  String totalLabel = 'المجموع',
}) async {
  await pages.heading(title, color: color, trailing: trailing);
  pages.tableHeader(cols, titles, color);
  final double reserve = totalLines == null ? 0 : 28.0 + totalLines.length * 34 + 34;
  for (int i = 0; i < rows.length; i++) {
    await pages.row(
      cols,
      rows[i],
      index: i,
      reserveAfter: i == rows.length - 1 ? reserve : 0,
      onNewPage: () async {
        await pages.heading('$title (تابع)', color: color);
        pages.tableHeader(cols, titles, color);
      },
    );
  }
  if (totalLines != null) {
    pages.totalRow(totalLabel, totalLines, color);
  } else {
    pages.y += 30;
  }
}

TextPainter _num(int i, double w) => cell('$i', w, size: 19, color: AppColors.muted, align: TextAlign.center);

TextPainter _date(DateTime d, double w) =>
    cell('${formatDate(d)}\n${formatTime(d)}', w, size: 18, color: AppColors.muted, align: TextAlign.center);

// --------------------------------------------------------------- جرد الفترة

const List<double> _payCols = <double>[56, 190, 280, 362, 240];
const List<String> _payTitles = <String>['#', 'التاريخ', 'الاسم', 'البيان', 'المبلغ'];

const List<double> _goodsCols = <double>[56, 170, 230, 272, 200, 200];
const List<String> _goodsTitles = <String>['#', 'التاريخ', 'المورّد', 'الصنف والكمية', 'القيمة', 'المدفوع / الباقي'];

const List<double> _saleCols = <double>[56, 160, 200, 252, 170, 140, 150];
const List<String> _saleTitles = <String>['#', 'التاريخ', 'الزبون', 'البيان', 'المبلغ', 'الربح', 'الباقي'];

const List<double> _prodCols = <double>[56, 220, 300, 220, 332];
const List<String> _prodTitles = <String>['#', 'التاريخ', 'النوع', 'العدد', 'ملاحظات'];

const List<double> _catCols = <double>[560, 200, 368];
const List<String> _catTitles = <String>['الفئة', 'العمليات', 'المصروف'];

const List<double> _accCols = <double>[56, 452, 310, 310];
const List<String> _accTitles = <String>['#', 'الاسم', 'إلو (علينا)', 'عليه (إلنا)'];

/// تقرير فترة كامل: الملخص، جدول لكل نوع، المصاريف حسب الفئة، والحسابات المفتوحة.
Future<Uint8List> buildPeriodReportPdf({
  required String periodLabel,
  String? filterLabel,
  required List<Entry> entries,
  required Iterable<PartyAccount> accounts,
  required String fallbackCurrency,
}) async {
  final ui.Image? logo = await loadLogo();
  final PeriodSummary s = PeriodSummary(entries);
  final String fb = fallbackCurrency;
  final PdfPages pages = PdfPages(
    logo: logo,
    periodLabel: periodLabel,
    docTitle: filterLabel == null || filterLabel.isEmpty ? 'جرد الفترة' : 'جرد: $filterLabel',
    shortTitle: 'جرد',
  );
  pages.begin(firstPage: true);

  // الملخص
  await pages.heading('الملخص', trailing: '${entries.length} عملية');
  final List<(String, String, Color)> kv = <(String, String, Color)>[
    ('المقبوض (داخل للصندوق)', moneyLines(s.cashIn, fb).join(' + '), const Color(0xFF5BE3B0)),
    ('المدفوع (طالع من الصندوق)', moneyLines(s.cashOut, fb).join(' + '), const Color(0xFFFF8A80)),
    if (!isZeroMap(s.expenses)) ('المصاريف', moneyLines(s.expenses, fb).join(' + '), Colors.white),
    if (!isZeroMap(s.salesValue)) ('المبيعات', moneyLines(s.salesValue, fb).join(' + '), Colors.white),
    if (!isZeroMap(s.salesProfit)) ('ربح المبيعات', moneyLines(s.salesProfit, fb).join(' + '), Colors.white),
    ('صافي الصندوق', moneyLines(s.net, fb).join(' + '), AppColors.orange),
  ];
  await pages.keyValueBox(kv);

  // بطاقات الكميات
  final List<(String, String, String, Color)> cards = <(String, String, String, Color)>[];
  for (final BlockProduct b in BlockProduct.all) {
    final double sold = s.piecesSold[b.key] ?? 0;
    final double made = s.produced[b.key] ?? 0;
    if (sold == 0 && made == 0) continue;
    cards.add((b.title, 'مبيع ${formatQty(sold)}', 'إنتاج ${formatQty(made)} قطعة', b.color));
  }
  if (cards.isNotEmpty) {
    await pages.cards(cards);
    pages.y += 12;
  }

  // التسليمات
  final List<Entry> pays = entries.where((Entry e) => e.type == EntryType.pay).toList();
  if (pays.isNotEmpty) {
    await _simpleTable(
      pages,
      title: 'التسليمات (مصاري طلعت)',
      color: AppColors.out,
      trailing: '${pays.length} عملية',
      cols: _payCols,
      titles: _payTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < pays.length; i++)
          <TextPainter>[
            _num(i + 1, _payCols[0]),
            _date(pays[i].at, _payCols[1]),
            cell(_partyOf(pays[i]), _payCols[2], size: 21, weight: FontWeight.w700),
            cell(describeEntry(pays[i]), _payCols[3], size: 19),
            cell(formatMoney(pays[i].amount, pays[i].currency), _payCols[4],
                size: 21, weight: FontWeight.w700, align: TextAlign.center),
          ],
      ],
      totalLines: moneyLines(s.paid, fb),
    );
  }

  // القبض
  final List<Entry> collects = entries.where((Entry e) => e.type == EntryType.collect).toList();
  if (collects.isNotEmpty) {
    await _simpleTable(
      pages,
      title: 'القبض (مصاري دخلت)',
      color: AppColors.inn,
      trailing: '${collects.length} عملية',
      cols: _payCols,
      titles: _payTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < collects.length; i++)
          <TextPainter>[
            _num(i + 1, _payCols[0]),
            _date(collects[i].at, _payCols[1]),
            cell(_partyOf(collects[i]), _payCols[2], size: 21, weight: FontWeight.w700),
            cell(describeEntry(collects[i]), _payCols[3], size: 19),
            cell(formatMoney(collects[i].amount, collects[i].currency), _payCols[4],
                size: 21, weight: FontWeight.w700, align: TextAlign.center),
          ],
      ],
      totalLines: moneyLines(s.collected, fb),
    );
  }

  // البضاعة
  final List<Entry> goods = entries.where((Entry e) => e.type == EntryType.goods).toList();
  if (goods.isNotEmpty) {
    await _simpleTable(
      pages,
      title: 'البضاعة المستلمة',
      color: AppColors.goods,
      trailing: '${goods.length} عملية',
      cols: _goodsCols,
      titles: _goodsTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < goods.length; i++)
          <TextPainter>[
            _num(i + 1, _goodsCols[0]),
            _date(goods[i].at, _goodsCols[1]),
            cell(_partyOf(goods[i]), _goodsCols[2], size: 21, weight: FontWeight.w700),
            cell(describeEntry(goods[i]), _goodsCols[3], size: 19),
            cell(formatMoney(goods[i].amount, goods[i].currency), _goodsCols[4],
                size: 20, weight: FontWeight.w700, align: TextAlign.center),
            cell(
              goods[i].remaining > 0.005
                  ? 'دفع ${formatNumber(goods[i].paidNow)}\nباقي ${formatMoney(goods[i].remaining, goods[i].currency)}'
                  : 'مدفوعة',
              _goodsCols[5],
              size: 18,
              color: goods[i].remaining > 0.005 ? AppColors.out : AppColors.inn,
              align: TextAlign.center,
            ),
          ],
      ],
      totalLines: moneyLines(s.goods, fb),
    );
    if (!isZeroMap(s.goodsDebt)) {
      pages.y -= 20;
      pages.infoLine('الباقي للموردين من هالبضاعة: ${moneyLines(s.goodsDebt, fb).join(' + ')}', color: AppColors.out);
      pages.y += 24;
    }
  }

  // المبيعات
  final List<Entry> sales = entries.where((Entry e) => e.type == EntryType.sale).toList();
  if (sales.isNotEmpty) {
    await _simpleTable(
      pages,
      title: 'المبيعات',
      color: AppColors.sale,
      trailing: '${sales.length} بيعة • ${formatQty(s.totalPiecesSold)} قطعة',
      cols: _saleCols,
      titles: _saleTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < sales.length; i++)
          <TextPainter>[
            _num(i + 1, _saleCols[0]),
            _date(sales[i].at, _saleCols[1]),
            cell(_partyOf(sales[i]), _saleCols[2], size: 20, weight: FontWeight.w700),
            cell(describeEntry(sales[i]), _saleCols[3], size: 18),
            cell(formatMoney(sales[i].saleTotal, sales[i].currency), _saleCols[4],
                size: 19, weight: FontWeight.w700, align: TextAlign.center),
            cell(formatNumber(sales[i].profit), _saleCols[5],
                size: 19,
                color: sales[i].profit < 0 ? AppColors.out : AppColors.inn,
                align: TextAlign.center),
            cell(sales[i].remaining > 0.005 ? formatNumber(sales[i].remaining) : 'مقبوضة', _saleCols[6],
                size: 18,
                color: sales[i].remaining > 0.005 ? AppColors.out : AppColors.inn,
                align: TextAlign.center),
          ],
      ],
      totalLines: moneyLines(s.salesValue, fb),
      totalLabel: 'مجموع المبيعات',
    );
    final List<(String, String, Color)> sk = <(String, String, Color)>[
      ('قيمة المبيعات', moneyLines(s.salesValue, fb).join(' + '), Colors.white),
      ('التكلفة', moneyLines(s.salesCost, fb).join(' + '), Colors.white),
      if (!isZeroMap(s.transportOnPlant)) ('نقل على المكبس', moneyLines(s.transportOnPlant, fb).join(' + '), Colors.white),
      if (!isZeroMap(s.salesDebt)) ('ديون على الزبائن', moneyLines(s.salesDebt, fb).join(' + '), const Color(0xFFFF8A80)),
      ('صافي ربح المبيعات', moneyLines(s.salesProfit, fb).join(' + '), const Color(0xFF5BE3B0)),
    ];
    await pages.keyValueBox(sk);
    pages.y += 10;
  }

  // الإنتاج
  final List<Entry> prod = entries.where((Entry e) => e.type == EntryType.production).toList();
  if (prod.isNotEmpty) {
    final List<String> lines = <String>[
      for (final BlockProduct b in BlockProduct.all)
        if ((s.produced[b.key] ?? 0) > 0) '${b.title}: ${formatQty(s.produced[b.key]!)}',
    ];
    await _simpleTable(
      pages,
      title: 'الإنتاج',
      color: AppColors.production,
      trailing: '${formatQty(s.totalProduced)} قطعة',
      cols: _prodCols,
      titles: _prodTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < prod.length; i++)
          <TextPainter>[
            _num(i + 1, _prodCols[0]),
            _date(prod[i].at, _prodCols[1]),
            cell(BlockProduct.byKey(prod[i].product).title, _prodCols[2], size: 21, weight: FontWeight.w700),
            cell('${formatQty(prod[i].pieces)} قطعة', _prodCols[3], size: 21, align: TextAlign.center),
            cell((prod[i].details ?? '').trim(), _prodCols[4], size: 19),
          ],
      ],
      totalLines: lines,
    );
  }

  // المصاريف حسب الفئة
  if (s.expenseBy.isNotEmpty) {
    final Map<String, int> counts = <String, int>{};
    for (final Entry e in entries) {
      if (e.expense != 0) {
        final String k = e.category ?? ExpenseCategory.other.key;
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    final List<ExpenseCategory> cats =
        ExpenseCategory.all.where((ExpenseCategory c) => s.expenseBy.containsKey(c.key)).toList();
    await _simpleTable(
      pages,
      title: 'المصاريف حسب الفئة',
      color: AppColors.navy,
      trailing: '${cats.length} فئة',
      cols: _catCols,
      titles: _catTitles,
      rows: <List<TextPainter>>[
        for (final ExpenseCategory c in cats)
          <TextPainter>[
            cell(c.title, _catCols[0], size: 22, weight: FontWeight.w700, color: c.color),
            cell('${counts[c.key] ?? 0}', _catCols[1], size: 21, align: TextAlign.center),
            cell(moneyLines(s.expenseBy[c.key]!, fb).join('\n'), _catCols[2],
                size: 21, weight: FontWeight.w700, align: TextAlign.center),
          ],
      ],
      totalLines: moneyLines(s.expenses, fb),
      totalLabel: 'مجموع المصاريف',
    );
  }

  // الحسابات المفتوحة
  final List<PartyAccount> open = accounts.where((PartyAccount a) => !a.isSettled).toList()
    ..sort((PartyAccount a, PartyAccount b) => a.name.compareTo(b.name));
  if (open.isNotEmpty) {
    final BalanceTotals t = BalanceTotals(open);
    await _simpleTable(
      pages,
      title: 'الحسابات المفتوحة',
      color: AppColors.navy,
      trailing: '${open.length} شخص',
      cols: _accCols,
      titles: _accTitles,
      rows: <List<TextPainter>>[
        for (int i = 0; i < open.length; i++)
          <TextPainter>[
            _num(i + 1, _accCols[0]),
            cell(open[i].name, _accCols[1], size: 21, weight: FontWeight.w700),
            cell(isZeroMap(open[i].weOwe) ? '' : moneyLines(open[i].weOwe, fb).join('\n'), _accCols[2],
                size: 20, weight: FontWeight.w700, color: AppColors.out, align: TextAlign.center),
            cell(isZeroMap(open[i].owesUs) ? '' : moneyLines(open[i].owesUs, fb).join('\n'), _accCols[3],
                size: 20, weight: FontWeight.w700, color: AppColors.inn, align: TextAlign.center),
          ],
      ],
    );
    await pages.keyValueBox(<(String, String, Color)>[
      ('علينا للناس', isZeroMap(t.weOwe) ? '—' : moneyLines(t.weOwe, fb).join(' + '), const Color(0xFFFF8A80)),
      ('إلنا عند الناس', isZeroMap(t.owedToUs) ? '—' : moneyLines(t.owedToUs, fb).join(' + '), const Color(0xFF5BE3B0)),
    ]);
  }

  if (entries.isEmpty) {
    pages.infoLine('ما في عمليات بهالفترة.', color: AppColors.muted);
    pages.y += 20;
  }

  await pages.signatures();
  await pages.finish();
  logo?.dispose();
  return assemblePdf(pages, 'Makbas Alsahn report');
}

// --------------------------------------------------------------- كشف حساب

const List<double> _stCols = <double>[50, 170, 388, 170, 170, 180];
const List<String> _stTitles = <String>['#', 'التاريخ', 'البيان', 'إلو', 'عليه', 'الرصيد'];

/// كشف حساب شخص: كل العمليات من الأقدم للأحدث مع الرصيد بعد كل عملية.
Future<Uint8List> buildPartyStatementPdf({
  required PartyAccount account,
  required List<Entry> entries,
  required String fallbackCurrency,
}) async {
  final ui.Image? logo = await loadLogo();
  final String fb = fallbackCurrency;
  final List<Entry> list = List<Entry>.of(entries)..sort((Entry a, Entry b) => a.at.compareTo(b.at));
  final String period = list.isEmpty
      ? 'كل العمليات'
      : 'من ${formatDate(list.first.at)} إلى ${formatDate(list.last.at)}';
  final PdfPages pages = PdfPages(
    logo: logo,
    periodLabel: period,
    docTitle: 'كشف حساب: ${account.name}',
    shortTitle: 'كشف حساب ${account.name}',
  );
  pages.begin(firstPage: true);

  final List<MapEntry<String, double>> bal =
      account.balance.entries.where((MapEntry<String, double> e) => e.value.abs() > 0.005).toList();
  await pages.heading('الرصيد', trailing: '${list.length} عملية');
  await pages.keyValueBox(<(String, String, Color)>[
    if (!isZeroMap(account.paidTo)) ('سلّمناه', moneyLines(account.paidTo, fb).join(' + '), Colors.white),
    if (!isZeroMap(account.receivedFrom)) ('قبضنا منه', moneyLines(account.receivedFrom, fb).join(' + '), Colors.white),
    if (!isZeroMap(account.goodsFrom)) ('بضاعة منه', moneyLines(account.goodsFrom, fb).join(' + '), Colors.white),
    if (!isZeroMap(account.salesTo)) ('مبيعات إلو', moneyLines(account.salesTo, fb).join(' + '), Colors.white),
    (
      'الرصيد',
      bal.isEmpty ? 'مسدّد' : bal.map((MapEntry<String, double> e) => balanceText(e.value, e.key)).join(' + '),
      bal.isEmpty ? Colors.white : (bal.first.value > 0 ? const Color(0xFFFF8A80) : const Color(0xFF5BE3B0)),
    ),
  ]);
  if (bal.isNotEmpty) {
    pages.infoLine(
      bal.first.value > 0
          ? '«إلو» يعني المكبس لازم يدفعلو هالمبلغ.'
          : '«عليه» يعني هو لازم يدفع للمكبس هالمبلغ.',
      size: 20,
      color: AppColors.muted,
    );
    pages.y += 16;
  }

  if (list.isNotEmpty) {
    await pages.heading('حركة الحساب', trailing: period);
    pages.tableHeader(_stCols, _stTitles, AppColors.navy);
    final Map<String, double> running = <String, double>{};
    for (int i = 0; i < list.length; i++) {
      final Entry e = list[i];
      final double eff = e.balanceEffect;
      if (eff != 0) addAmount(running, e.currency, eff);
      final String head = '${e.type.title}${e.type == EntryType.pay || e.type == EntryType.collect ? ' ${formatMoney(e.amount, e.currency)}' : ''}';
      final String desc = <String>[head, describeEntry(e)].where((String t) => t.trim().isNotEmpty).join('\n');
      final String credit = eff > 0.005 ? formatMoney(eff, e.currency) : '';
      final String debit = eff < -0.005 ? formatMoney(-eff, e.currency) : '';
      final String runText = eff == 0 ? '—' : balanceText(running[e.currency] ?? 0, e.currency);
      await pages.row(
        _stCols,
        <TextPainter>[
          _num(i + 1, _stCols[0]),
          _date(e.at, _stCols[1]),
          cell(desc, _stCols[2], size: 19),
          cell(credit, _stCols[3], size: 19, weight: FontWeight.w700, color: AppColors.out, align: TextAlign.center),
          cell(debit, _stCols[4], size: 19, weight: FontWeight.w700, color: AppColors.inn, align: TextAlign.center),
          cell(runText, _stCols[5], size: 18, weight: FontWeight.w600, align: TextAlign.center),
        ],
        index: i,
        reserveAfter: i == list.length - 1 ? 28.0 + (bal.isEmpty ? 1 : bal.length) * 34 + 34 : 0,
        onNewPage: () async {
          await pages.heading('حركة الحساب (تابع)');
          pages.tableHeader(_stCols, _stTitles, AppColors.navy);
        },
      );
    }
    pages.totalRow(
      'الرصيد النهائي',
      bal.isEmpty ? <String>['مسدّد'] : <String>[for (final MapEntry<String, double> e in bal) balanceText(e.value, e.key)],
      AppColors.navy,
    );
  }

  await pages.signatures(titles: <String>['توقيع صاحب المكبس', 'توقيع ${account.name}']);
  await pages.finish();
  logo?.dispose();
  return assemblePdf(pages, 'Makbas Alsahn account');
}

// --------------------------------------------------------------- فاتورة / سند

const List<double> _invCols = <double>[56, 420, 190, 222, 240];
const List<String> _invTitles = <String>['#', 'البيان', 'العدد', 'السعر', 'المجموع'];

void _infoBox(PdfPages pages, List<(String, String)> items) {
  const double boxH = 104;
  final ui.RRect info = ui.RRect.fromRectAndRadius(
    ui.Rect.fromLTWH(kMargin, pages.y, kContentW, boxH),
    const ui.Radius.circular(16),
  );
  pages.canvas.drawRRect(info, fill(const Color(0xFFF5F7FB)));
  pages.canvas.drawRRect(
    info,
    ui.Paint()
      ..color = kGrid
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  final double w = kContentW / items.length;
  for (int i = 0; i < items.length; i++) {
    final double x = kMargin + kContentW - w * (i + 1) + 24;
    tp(items[i].$1, w - 48, size: 20, color: AppColors.muted).paint(pages.canvas, ui.Offset(x, pages.y + 12));
    tp(items[i].$2, w - 48, size: 26, weight: FontWeight.w700, maxLines: 1).paint(pages.canvas, ui.Offset(x, pages.y + 40));
  }
  pages.y += boxH + 30;
}

/// فاتورة بيع (للزبون) أو كشف داخلي فيه التكلفة والربح.
Future<Uint8List> buildSaleInvoicePdf(Entry s, {required bool internal}) async {
  final ui.Image? logo = await loadLogo();
  final BlockProduct p = BlockProduct.byKey(s.product);
  final String number = s.id == null ? '' : ' رقم ${s.id}';
  final String cur = s.currency;
  final PdfPages pages = PdfPages(
    logo: logo,
    periodLabel: formatDate(s.at),
    docTitle: internal ? 'كشف بيعة (داخلي)$number' : 'فاتورة بيع$number',
    shortTitle: internal ? 'كشف بيعة' : 'فاتورة',
  );
  pages.begin(firstPage: true);

  await pages.heading('معلومات البيعة');
  _infoBox(pages, <(String, String)>[
    ('اسم الزبون', _partyOf(s)),
    ('تاريخ البيع / التسليم', formatDateTime(s.at)),
  ]);

  pages.tableHeader(_invCols, _invTitles, AppColors.navy);
  final List<List<String>> lines = <List<String>>[
    <String>[p.title, formatQty(s.pieces), formatMoney(s.unitPrice ?? 0, cur), formatMoney(s.saleValue, cur)],
  ];
  if (s.transportTotal > 0 && (s.transportOnCustomer || internal)) {
    final int cap = s.truckCapacity ?? 0;
    final String capText = cap > 0 ? ' (حمولة ${formatNumber(cap.toDouble())} قطعة)' : '';
    lines.add(<String>[
      'أجرة نقل$capText${internal ? (s.transportOnCustomer ? ' - على الزبون' : ' - على المكبس') : ''}',
      '${s.trips ?? 0} نقلة',
      formatMoney(s.tripFee ?? 0, cur),
      formatMoney(s.transportTotal, cur),
    ]);
  }
  for (int i = 0; i < lines.length; i++) {
    final List<String> l = lines[i];
    await pages.row(
      _invCols,
      <TextPainter>[
        _num(i + 1, _invCols[0]),
        cell(l[0], _invCols[1], size: 23, weight: FontWeight.w700),
        cell(l[1], _invCols[2], size: 22, align: TextAlign.center),
        cell(l[2], _invCols[3], size: 22, align: TextAlign.center),
        cell(l[3], _invCols[4], size: 23, weight: FontWeight.w700, align: TextAlign.center, color: AppColors.navy),
      ],
      index: i + 1,
      onNewPage: () async {
        pages.tableHeader(_invCols, _invTitles, AppColors.navy);
      },
    );
  }
  pages.y += 30;

  await pages.keyValueBox(<(String, String, Color)>[
    if (!s.transportOnCustomer && s.transportTotal > 0 && !internal) ('النقل', 'على حساب المكبس', Colors.white),
    ('المبلغ المطلوب', formatMoney(s.saleTotal, cur), Colors.white),
    ('المدفوع', formatMoney(s.paidNow, cur), Colors.white),
    if (s.remaining > 0.005)
      ('الباقي على الزبون', formatMoney(s.remaining, cur), AppColors.orange)
    else
      ('الحالة', 'مدفوعة بالكامل', AppColors.orange),
  ]);

  final String notes = (s.details ?? '').trim();
  if (notes.isNotEmpty) {
    await pages.ensure(80);
    pages.infoLine('ملاحظات: $notes');
    pages.y += 20;
  }

  if (internal) {
    await pages.heading('حساب الربح (داخلي)', color: const Color(0xFF0E8A63));
    await pages.keyValueBox(<(String, String, Color)>[
      ('قيمة البلوك (${formatQty(s.pieces)} × ${formatNumber(s.unitPrice ?? 0)})', formatMoney(s.saleValue, cur), Colors.white),
      ('التكلفة (${formatQty(s.pieces)} × ${formatNumber(s.unitCost ?? 0)})', formatMoney(s.costTotal, cur), Colors.white),
      if (s.transportTotal > 0 && !s.transportOnCustomer) ('أجرة النقل على المكبس', formatMoney(s.transportTotal, cur), Colors.white),
      (s.profit < 0 ? 'خسارة' : 'صافي الربح', formatMoney(s.profit, cur),
          s.profit < 0 ? const Color(0xFFFF8A80) : const Color(0xFF5BE3B0)),
    ]);
  }

  await pages.signatures(titles: const <String>['توقيع البائع', 'توقيع المستلم (الزبون)']);
  await pages.finish();
  logo?.dispose();
  return assemblePdf(pages, 'Makbas Alsahn sale');
}

/// سند لعملية تسليم / قبض / استلام بضاعة / إنتاج.
Future<Uint8List> buildReceiptPdf(Entry e) async {
  final ui.Image? logo = await loadLogo();
  final String number = e.id == null ? '' : ' رقم ${e.id}';
  final String docTitle = switch (e.type) {
    EntryType.pay => 'سند تسليم$number',
    EntryType.collect => 'سند قبض$number',
    EntryType.goods => 'سند استلام بضاعة$number',
    EntryType.production => 'تسجيل إنتاج$number',
    EntryType.sale => 'فاتورة بيع$number',
  };
  final PdfPages pages = PdfPages(
    logo: logo,
    periodLabel: formatDate(e.at),
    docTitle: docTitle,
    shortTitle: e.type.title,
  );
  pages.begin(firstPage: true);
  final String cur = e.currency;

  await pages.heading('المعلومات', color: e.type.color);
  _infoBox(pages, <(String, String)>[
    (
      switch (e.type) {
        EntryType.pay => 'المستلم',
        EntryType.collect => 'الدافع',
        EntryType.goods => 'المورّد',
        EntryType.sale => 'الزبون',
        EntryType.production => 'النوع',
      },
      e.type == EntryType.production ? BlockProduct.byKey(e.product).title : _partyOf(e),
    ),
    ('التاريخ', formatDateTime(e.at)),
  ]);

  final List<(String, String, Color)> rows = <(String, String, Color)>[];
  switch (e.type) {
    case EntryType.pay:
    case EntryType.collect:
      if (e.category != null && e.type == EntryType.pay) {
        rows.add(('البيان', ExpenseCategory.byKey(e.category).title, Colors.white));
      }
      rows.add(('النوع', e.settles ? (e.type == EntryType.pay ? 'دفعة من حسابه' : 'دفعة على حسابه') : (e.type == EntryType.pay ? 'مصروف' : 'إيراد'), Colors.white));
      rows.add(('المبلغ', formatMoney(e.amount, cur), AppColors.orange));
      break;
    case EntryType.goods:
      rows.add(('الصنف', e.category == null ? 'بضاعة' : ExpenseCategory.byKey(e.category).title, Colors.white));
      if (e.quantity != null) rows.add(('الكمية', '${formatQty(e.quantity!)} ${e.unit ?? ''}'.trim(), Colors.white));
      rows.add(('القيمة', formatMoney(e.amount, cur), Colors.white));
      rows.add(('المدفوع', formatMoney(e.paidNow, cur), Colors.white));
      rows.add(e.remaining > 0.005
          ? ('الباقي للمورّد', formatMoney(e.remaining, cur), AppColors.orange)
          : ('الحالة', 'مدفوعة بالكامل', AppColors.orange));
      break;
    case EntryType.production:
      rows.add(('العدد', '${formatQty(e.pieces)} قطعة', AppColors.orange));
      break;
    case EntryType.sale:
      rows.add(('المبلغ', formatMoney(e.saleTotal, cur), AppColors.orange));
      break;
  }
  await pages.keyValueBox(rows);

  final String notes = (e.details ?? '').trim();
  if (notes.isNotEmpty) {
    await pages.ensure(80);
    pages.infoLine('ملاحظات: $notes');
    pages.y += 20;
  }

  final List<String> sigs = switch (e.type) {
    EntryType.pay => <String>['توقيع المسلّم', 'توقيع المستلم'],
    EntryType.collect => <String>['توقيع المستلم (المكبس)', 'توقيع الدافع'],
    EntryType.goods => <String>['توقيع المستلم (المكبس)', 'توقيع المورّد'],
    _ => <String>['توقيع المسؤول', 'توقيع صاحب المكبس'],
  };
  await pages.signatures(titles: sigs);
  await pages.finish();
  logo?.dispose();
  return assemblePdf(pages, 'Makbas Alsahn receipt');
}
