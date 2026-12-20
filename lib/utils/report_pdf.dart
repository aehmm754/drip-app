import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart' show PdfColor, PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;

import '../models/block.dart';
import '../models/category.dart';
import '../models/payment.dart';
import '../models/sale.dart';
import '../theme.dart';
import 'format.dart';
import 'report_export.dart';
import 'sales_summary.dart';

// الصفحات تُرسم بمحرك نصوص Flutter نفسه (لضمان اتصال الحروف العربية بشكل صحيح)،
// بدقة عالية، ثم تُضمَّن داخل ملف PDF بمقاس A4.

const double _pageW = 1240;
const double _pageH = 1754;
const double _renderScale = 1.6; // دقة الطباعة (حوالي 240 نقطة/إنش)
const double _margin = 56;
const double _contentW = _pageW - _margin * 2;
const double _footerH = 96;
const double _cellPad = 12;

const Color _zebra = Color(0xFFF5F7FB);
const Color _grid = Color(0xFFDDE3EC);

// جدول الدفعات (من اليمين لليسار): # | المستلم | الكمية / التفاصيل | التاريخ والوقت | المبلغ
const List<double> _payCols = <double>[56, 250, 386, 206, 230];
const List<String> _payTitles = <String>['#', 'المستلم', 'الكمية / التفاصيل', 'التاريخ والوقت', 'المبلغ'];

// جدول الأشخاص: # | الاسم | الأقسام | عدد الدفعات | المجموع
const List<double> _personCols = <double>[56, 300, 330, 150, 292];
const List<String> _personTitles = <String>['#', 'الاسم', 'الأقسام', 'عدد الدفعات', 'المجموع المستلم'];

TextPainter _tp(
  String text,
  double width, {
  double size = 24,
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.text,
  TextAlign align = TextAlign.right,
  int? maxLines,
  double height = 1.35,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      ),
    ),
    textDirection: TextDirection.rtl,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: maxLines == null ? null : '...',
  );
  painter.layout(minWidth: width, maxWidth: width);
  return painter;
}

ui.Paint _fill(Color c) => ui.Paint()..color = c;

/// بيانات شخص واحد لجدول "مجموع كل شخص".
class _PersonRow {
  _PersonRow(this.name);
  final String name;
  final Map<String, double> totals = <String, double>{};
  final Set<String> categories = <String>{};
  int count = 0;
}

class _Pages {
  _Pages({
    required this.logo,
    required this.periodLabel,
    required this.issuedAt,
    this.docTitle = 'كشف جرد المصاريف والدفعات',
    this.shortTitle = 'كشف جرد',
  });

  final String docTitle;
  final String shortTitle;

  final ui.Image? logo;
  final String periodLabel;
  final DateTime issuedAt;

  final List<Uint8List> done = <Uint8List>[];
  late ui.PictureRecorder _recorder;
  late ui.Canvas canvas;
  double y = _margin;
  int pageNo = 0;

  double get _bottom => _pageH - _footerH;

  void begin({required bool firstPage}) {
    pageNo++;
    _recorder = ui.PictureRecorder();
    canvas = ui.Canvas(_recorder);
    canvas.scale(_renderScale);
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, _pageW, _pageH), _fill(Colors.white));
    if (firstPage) {
      _bigHeader();
    } else {
      _smallHeader();
    }
  }

  // ----------------------------------------------------------- الترويسة

  void _drawLogo(double x, double top, double size) {
    final ui.Image? img = logo;
    final ui.RRect r = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(x, top, size, size),
      ui.Radius.circular(size * 0.22),
    );
    canvas.drawRRect(r.inflate(4), _fill(Colors.white));
    if (img == null) return;
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      r.outerRect,
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    canvas.restore();
  }

  void _bigHeader() {
    const double h = 250;
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, _pageW, h), _fill(AppColors.navy));
    canvas.drawRect(const ui.Rect.fromLTWH(0, h, _pageW, 10), _fill(AppColors.orange));

    // الشعار على اليمين
    const double logoSize = 150;
    _drawLogo(_pageW - _margin - logoSize, 50, logoSize);

    const double textRight = _pageW - _margin - logoSize - 36;
    const double textW = textRight - _margin;
    _tp('مكبس الصحن', textW, size: 64, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, const ui.Offset(_margin, 44));
    _tp(docTitle, textW, size: 30, weight: FontWeight.w600, color: AppColors.orange)
        .paint(canvas, const ui.Offset(_margin, 136));
    _tp(
      'تاريخ الإصدار: ${formatDateTime(issuedAt)}',
      textW,
      size: 22,
      color: const Color(0xCCFFFFFF),
    ).paint(canvas, const ui.Offset(_margin, 186));
    y = h + 10 + 36;
  }

  void _smallHeader() {
    const double h = 96;
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, _pageW, h), _fill(AppColors.navy));
    canvas.drawRect(const ui.Rect.fromLTWH(0, h, _pageW, 6), _fill(AppColors.orange));
    _drawLogo(_pageW - _margin - 60, 18, 60);
    _tp('مكبس الصحن', 400, size: 30, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, const ui.Offset(_pageW - _margin - 60 - 24 - 400, 26));
    _tp('$shortTitle - $periodLabel', 560, size: 22, color: const Color(0xCCFFFFFF), align: TextAlign.left)
        .paint(canvas, const ui.Offset(_margin, 34));
    y = h + 6 + 30;
  }

  void _footer() {
    canvas.drawRect(ui.Rect.fromLTWH(_margin, _pageH - 70, _contentW, 2), _fill(_grid));
    _tp('مكبس الصحن  •  $shortTitle - $periodLabel', _contentW - 200, size: 19, color: AppColors.muted)
        .paint(canvas, ui.Offset(_margin + 200, _pageH - 58));
  }

  Future<void> _end() async {
    final ui.Picture picture = _recorder.endRecording();
    final ui.Image image = await picture.toImage(
      (_pageW * _renderScale).round(),
      (_pageH * _renderScale).round(),
    );
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data != null) {
      done.add(data.buffer.asUint8List());
    }
  }

  Future<void> newPage() async {
    _footer();
    await _end();
    begin(firstPage: false);
  }

  Future<void> finish() async {
    _footer();
    await _end();
  }

  Future<void> ensure(double h) async {
    if (y + h > _bottom) {
      await newPage();
    }
  }

  // ----------------------------------------------------------- عناصر عامة

  Future<void> heading(String text, {Color color = AppColors.navy, String? trailing}) async {
    await ensure(140);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(_pageW - _margin - 10, y + 4, 10, 44),
        const ui.Radius.circular(5),
      ),
      _fill(color),
    );
    final TextPainter t = _tp(text, _contentW - 330, size: 34, weight: FontWeight.w700, color: color);
    t.paint(canvas, ui.Offset(_margin + 330 - 24, y));
    if (trailing != null) {
      _tp(trailing, 320, size: 22, color: AppColors.muted, align: TextAlign.left)
          .paint(canvas, ui.Offset(_margin, y + 12));
    }
    y += t.height + 16;
  }

  void infoLine(String label, String value) {
    final TextPainter t = _tp('$label  $value', _contentW, size: 24, color: AppColors.text);
    t.paint(canvas, ui.Offset(_margin, y));
    y += t.height + 4;
  }

  // ----------------------------------------------------------- الملخص

  Future<void> summary(ReportSnapshot s, Map<String, int> counts) async {
    await heading('ملخص الفترة', trailing: s.periodLabel);
    if (s.filterLabel != null) {
      infoLine('الفلتر المطبّق:', s.filterLabel!);
      y += 8;
    }

    // بطاقات الأقسام: صفّان × عمودان
    const double gap = 18;
    const double cardW = (_contentW - gap) / 2;
    const double cardH = 128;
    final List<PaymentCategory> cats = PaymentCategory.all;
    for (int i = 0; i < cats.length; i += 2) {
      await ensure(cardH + gap);
      for (int j = 0; j < 2 && i + j < cats.length; j++) {
        final PaymentCategory cat = cats[i + j];
        final double x = _pageW - _margin - cardW - j * (cardW + gap);
        _categoryCard(cat, x, y, cardW, cardH, s.categoryTotals[cat.key], counts[cat.key] ?? 0, s);
      }
      y += cardH + gap;
    }

    // المجموع الكلي
    final List<String> grand = moneyLines(s.grandTotals, s.fallbackCurrency);
    final double h = 70.0 + grand.length * 46;
    await ensure(h + 10);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(_margin, y, _contentW, h), const ui.Radius.circular(18)),
      _fill(AppColors.navy),
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(_pageW - _margin - 14, y + 16, 8, h - 32),
        const ui.Radius.circular(4),
      ),
      _fill(AppColors.orange),
    );
    final int total = counts.values.fold(0, (int a, int b) => a + b);
    _tp('المجموع الكلي للفترة', 520, size: 34, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, ui.Offset(_pageW - _margin - 40 - 520, y + 22));
    _tp('$total دفعة', 520, size: 22, color: const Color(0xCCFFFFFF))
        .paint(canvas, ui.Offset(_pageW - _margin - 40 - 520, y + 72));
    double ly = y + (h - grand.length * 46) / 2 - 4;
    for (final String line in grand) {
      _tp(line, 520, size: 38, weight: FontWeight.w700, color: AppColors.orange, align: TextAlign.left)
          .paint(canvas, ui.Offset(_margin + 30, ly));
      ly += 46;
    }
    y += h + 14;

    if (s.filterLabel != null) {
      final String filtered = moneyLines(s.filteredTotals, s.fallbackCurrency).join('  +  ');
      await ensure(76);
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(_margin, y, _contentW, 66), const ui.Radius.circular(14)),
        _fill(AppColors.orange.withAlpha(40)),
      );
      _tp('مجموع الدفعات المطابقة للفلتر (${s.rows.length} دفعة)', _contentW / 2, size: 24, weight: FontWeight.w700)
          .paint(canvas, ui.Offset(_margin + _contentW / 2 - 20, y + 16));
      _tp(filtered, _contentW / 2 - 40, size: 26, weight: FontWeight.w700, align: TextAlign.left)
          .paint(canvas, ui.Offset(_margin + 24, y + 14));
      y += 76;
    }
    y += 26;
  }

  void _categoryCard(
    PaymentCategory cat,
    double x,
    double top,
    double w,
    double h,
    Map<String, double>? totals,
    int count,
    ReportSnapshot s,
  ) {
    final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, top, w, h), const ui.Radius.circular(16));
    canvas.drawRRect(r, _fill(cat.color.withAlpha(22)));
    canvas.drawRRect(
      r,
      ui.Paint()
        ..color = cat.color.withAlpha(110)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x + w - 12, top + 14, 6, h - 28), const ui.Radius.circular(3)),
      _fill(cat.color),
    );
    _tp(cat.title, w - 200, size: 26, weight: FontWeight.w700, color: cat.color, maxLines: 1)
        .paint(canvas, ui.Offset(x + 170, top + 14));
    _tp('$count دفعة', 150, size: 20, color: AppColors.muted, align: TextAlign.left)
        .paint(canvas, ui.Offset(x + 20, top + 20));
    final List<String> lines = moneyLines(totals ?? <String, double>{}, s.fallbackCurrency);
    _tp(lines.join('\n'), w - 50, size: lines.length > 1 ? 24 : 30, weight: FontWeight.w700, maxLines: 2)
        .paint(canvas, ui.Offset(x + 20, top + (lines.length > 1 ? 54 : 62)));
  }

  // ----------------------------------------------------------- الجداول

  void tableHeader(List<double> cols, List<String> titles, Color color) {
    const double h = 58;
    canvas.drawRRect(
      ui.RRect.fromRectAndCorners(
        ui.Rect.fromLTWH(_margin, y, _contentW, h),
        topLeft: const ui.Radius.circular(12),
        topRight: const ui.Radius.circular(12),
      ),
      _fill(color),
    );
    double xr = _margin + _contentW;
    for (int i = 0; i < cols.length; i++) {
      final double x = xr - cols[i];
      final TextPainter t = _tp(
        titles[i],
        cols[i] - _cellPad * 2,
        size: 22,
        weight: FontWeight.w700,
        color: Colors.white,
        align: TextAlign.center,
        maxLines: 1,
      );
      t.paint(canvas, ui.Offset(x + _cellPad, y + (h - t.height) / 2));
      xr = x;
    }
    y += h;
  }

  /// يرسم صفاً كاملاً (النص لا يُختصر أبداً)، وينتقل لصفحة جديدة عند الحاجة.
  Future<void> row(
    List<double> cols,
    List<TextPainter> cells, {
    required int index,
    required Future<void> Function() onNewPage,
    Color? accent,
    double reserveAfter = 0,
  }) async {
    double h = 0;
    for (final TextPainter c in cells) {
      if (c.height > h) h = c.height;
    }
    h += 24;

    // آخر صف في الجدول ينتقل مع سطر المجموع حتى لا ينفصل المجموع عن جدوله
    if (y + h + reserveAfter > _bottom) {
      await newPage();
      await onNewPage();
    }

    canvas.drawRect(ui.Rect.fromLTWH(_margin, y, _contentW, h), _fill(index.isEven ? _zebra : Colors.white));
    // خطوط الجدول
    final ui.Paint grid = _fill(_grid);
    canvas.drawRect(ui.Rect.fromLTWH(_margin, y + h - 1.5, _contentW, 1.5), grid);
    canvas.drawRect(ui.Rect.fromLTWH(_margin, y, 1.5, h), grid);
    canvas.drawRect(ui.Rect.fromLTWH(_margin + _contentW - 1.5, y, 1.5, h), grid);
    double xr = _margin + _contentW;
    for (int i = 0; i < cols.length; i++) {
      final double x = xr - cols[i];
      if (i > 0) {
        canvas.drawRect(ui.Rect.fromLTWH(xr - 0.75, y, 1.5, h), grid);
      }
      cells[i].paint(canvas, ui.Offset(x + _cellPad, y + 12));
      xr = x;
    }
    if (accent != null) {
      canvas.drawRect(ui.Rect.fromLTWH(_margin + _contentW - 6, y, 6, h), _fill(accent));
    }
    y += h;
  }

  void totalRow(String label, List<String> amounts, Color color) {
    final double h = 30.0 + amounts.length * 36;
    canvas.drawRRect(
      ui.RRect.fromRectAndCorners(
        ui.Rect.fromLTWH(_margin, y, _contentW, h),
        bottomLeft: const ui.Radius.circular(12),
        bottomRight: const ui.Radius.circular(12),
      ),
      _fill(color.withAlpha(36)),
    );
    canvas.drawRect(ui.Rect.fromLTWH(_margin, y, _contentW, 3), _fill(color));
    _tp(label, _contentW / 2, size: 26, weight: FontWeight.w700, color: color)
        .paint(canvas, ui.Offset(_margin + _contentW / 2 - 24, y + (h - 36) / 2));
    _tp(amounts.join('\n'), _contentW / 2 - 40, size: 27, weight: FontWeight.w700, align: TextAlign.left)
        .paint(canvas, ui.Offset(_margin + 24, y + 14));
    y += h + 36;
  }

  // ----------------------------------------------------------- التوقيع

  Future<void> signatures({List<String> titles = const <String>['توقيع المستلم / المحاسب', 'توقيع صاحب المكبس']}) async {
    const double boxH = 140;
    await ensure(boxH + 70);
    y += 10;
    const double gap = 40;
    const double boxW = (_contentW - gap) / 2;
    for (int j = 0; j < 2; j++) {
      final double x = _pageW - _margin - boxW - j * (boxW + gap);
      final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, boxW, boxH), const ui.Radius.circular(16));
      canvas.drawRRect(
        r,
        ui.Paint()
          ..color = _grid
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      _tp(titles[j], boxW - 40, size: 23, weight: FontWeight.w700, color: AppColors.navy)
          .paint(canvas, ui.Offset(x + 20, y + 14));
      canvas.drawRect(ui.Rect.fromLTWH(x + 30, y + 96, boxW - 60, 2), _fill(AppColors.muted.withAlpha(120)));
      _tp('الاسم والتوقيع', boxW - 40, size: 18, color: AppColors.muted)
          .paint(canvas, ui.Offset(x + 20, y + 104));
    }
    y += boxH + 14;
    _tp('التاريخ:  ____ / ____ / ________', _contentW, size: 23, color: AppColors.text)
        .paint(canvas, ui.Offset(_margin, y));
    y += 44;
  }
}

Future<ui.Image?> _loadLogo() async {
  try {
    final ByteData data = await rootBundle.load('assets/icon/app_icon.png');
    final ui.Codec codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
    );
    final ui.FrameInfo frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    return null;
  }
}

List<TextPainter> _paymentCells(int index, Payment p) {
  final String details = (p.details ?? '').trim();
  return <TextPainter>[
    _tp('$index', _payCols[0] - _cellPad * 2, size: 20, color: AppColors.muted, align: TextAlign.center),
    _tp(p.name, _payCols[1] - _cellPad * 2, size: 23, weight: FontWeight.w700),
    _tp(details.isEmpty ? '-' : details, _payCols[2] - _cellPad * 2, size: 21,
        color: details.isEmpty ? AppColors.muted : AppColors.text),
    _tp('${formatDate(p.paidAt)}\n${formatTime(p.paidAt)}', _payCols[3] - _cellPad * 2,
        size: 20, align: TextAlign.center),
    _tp(formatMoney(p.amount, p.currency), _payCols[4] - _cellPad * 2,
        size: 23, weight: FontWeight.w700, align: TextAlign.center, color: AppColors.navy),
  ];
}

/// يبني ملف PDF (بمقاس A4) لكشف الجرد.
Future<Uint8List> buildReportPdf(ReportSnapshot s) async {
  final ui.Image? logo = await _loadLogo();
  final _Pages pages = _Pages(logo: logo, periodLabel: s.periodLabel, issuedAt: DateTime.now());
  pages.begin(firstPage: true);

  // عدد الدفعات لكل قسم (ضمن الدفعات المعروضة)
  final Map<String, int> counts = <String, int>{};
  for (final Payment p in s.rows) {
    counts[p.category] = (counts[p.category] ?? 0) + 1;
  }

  await pages.summary(s, counts);

  if (s.rows.isEmpty) {
    pages.infoLine('', 'لا توجد دفعات ضمن هذه الفترة / الفلاتر.');
  }

  // ---- جدول لكل قسم لحاله (من الأقدم للأحدث داخل القسم)
  for (final PaymentCategory cat in PaymentCategory.all) {
    final List<Payment> list = s.rows.where((Payment p) => p.category == cat.key).toList()
      ..sort((Payment a, Payment b) => a.paidAt.compareTo(b.paidAt));
    if (list.isEmpty) continue;

    final Map<String, double> sub = <String, double>{};
    for (final Payment p in list) {
      addAmount(sub, p.currency, p.amount);
    }
    final List<String> subLines = moneyLines(sub, s.fallbackCurrency);

    await pages.heading(cat.title, color: cat.color, trailing: '${list.length} دفعة');
    pages.tableHeader(_payCols, _payTitles, cat.color);
    int i = 0;
    for (final Payment p in list) {
      i++;
      await pages.row(
        _payCols,
        _paymentCells(i, p),
        index: i,
        reserveAfter: i == list.length ? 30.0 + subLines.length * 36 : 0,
        onNewPage: () async {
          await pages.heading('${cat.title} (تابع)', color: cat.color);
          pages.tableHeader(_payCols, _payTitles, cat.color);
        },
      );
    }
    pages.totalRow('مجموع ${cat.shortTitle}', subLines, cat.color);
  }

  // ---- مجموع كل شخص
  if (s.rows.isNotEmpty) {
    final Map<String, _PersonRow> people = <String, _PersonRow>{};
    for (final Payment p in s.rows) {
      final _PersonRow r = people.putIfAbsent(normalizeName(p.name), () => _PersonRow(p.name));
      addAmount(r.totals, p.currency, p.amount);
      r.categories.add(p.category);
      r.count++;
    }
    final List<_PersonRow> list = people.values.toList()
      ..sort((_PersonRow a, _PersonRow b) {
        final int byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.name.compareTo(b.name);
      });

    final List<String> all = moneyLines(s.filteredTotals, s.fallbackCurrency);
    await pages.heading('مجموع ما استلمه كل شخص', trailing: '${list.length} شخص');
    pages.tableHeader(_personCols, _personTitles, AppColors.navy);
    int i = 0;
    for (final _PersonRow r in list) {
      i++;
      final String cats = PaymentCategory.all
          .where((PaymentCategory c) => r.categories.contains(c.key))
          .map((PaymentCategory c) => c.shortTitle)
          .join('، ');
      await pages.row(
        _personCols,
        <TextPainter>[
          _tp('$i', _personCols[0] - _cellPad * 2, size: 20, color: AppColors.muted, align: TextAlign.center),
          _tp(r.name, _personCols[1] - _cellPad * 2, size: 23, weight: FontWeight.w700),
          _tp(cats, _personCols[2] - _cellPad * 2, size: 21),
          _tp('${r.count}', _personCols[3] - _cellPad * 2, size: 22, align: TextAlign.center),
          _tp(moneyLines(r.totals, s.fallbackCurrency).join('\n'), _personCols[4] - _cellPad * 2,
              size: 23, weight: FontWeight.w700, align: TextAlign.center, color: AppColors.navy),
        ],
        index: i,
        reserveAfter: i == list.length ? 30.0 + all.length * 36 : 0,
        onNewPage: () async {
          await pages.heading('مجموع ما استلمه كل شخص (تابع)');
          pages.tableHeader(_personCols, _personTitles, AppColors.navy);
        },
      );
    }
    pages.totalRow('المجموع', all, AppColors.navy);
  }

  await pages.signatures();
  await pages.finish();
  logo?.dispose();

  return _assemble(pages, 'كشف جرد مكبس الصحن');
}

/// يجمع صفحات الصور في ملف PDF مع ترقيم الصفحات.
Future<Uint8List> _assemble(_Pages pages, String title) async {
  final pw.Document doc = pw.Document(title: title, creator: 'Makbas Alsahn');
  final int total = pages.done.length;
  for (int i = 0; i < total; i++) {
    final pw.MemoryImage image = pw.MemoryImage(pages.done[i]);
    final String pageLabel = '${i + 1} / $total';
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) => pw.Stack(
          children: <pw.Widget>[
            pw.Image(
              image,
              width: PdfPageFormat.a4.width,
              height: PdfPageFormat.a4.height,
              fit: pw.BoxFit.fill,
            ),
            pw.Positioned(
              left: 28,
              bottom: 22,
              child: pw.Text(
                pageLabel,
                style: pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF6B7280)),
              ),
            ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

// =====================================================================
//                              المبيعات
// =====================================================================

extension _SalesDrawing on _Pages {
  /// بطاقة مفتاح/قيمة كحلية (للمجاميع).
  Future<void> keyValueBox(List<(String, String, Color)> rows) async {
    const double lineH = 50;
    final double h = 28.0 + rows.length * lineH;
    await ensure(h + 14);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(_margin, y, _contentW, h), const ui.Radius.circular(18)),
      _fill(AppColors.navy),
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(_pageW - _margin - 14, y + 16, 8, h - 32),
        const ui.Radius.circular(4),
      ),
      _fill(AppColors.orange),
    );
    double ly = y + 14;
    for (int i = 0; i < rows.length; i++) {
      final (String label, String value, Color color) = rows[i];
      final bool last = i == rows.length - 1;
      _tp(label, _contentW / 2 - 40, size: last ? 30 : 25, weight: last ? FontWeight.w700 : FontWeight.w600,
              color: last ? Colors.white : const Color(0xDDFFFFFF), maxLines: 1)
          .paint(canvas, ui.Offset(_margin + _contentW / 2, ly + (last ? 2 : 6)));
      _tp(value, _contentW / 2 - 30, size: last ? 32 : 27, weight: FontWeight.w700, color: color,
              align: TextAlign.left, maxLines: 1)
          .paint(canvas, ui.Offset(_margin + 30, ly + (last ? 0 : 4)));
      ly += lineH;
      if (i < rows.length - 1) {
        canvas.drawRect(ui.Rect.fromLTWH(_margin + 30, ly - 4, _contentW - 70, 1), _fill(const Color(0x33FFFFFF)));
      }
    }
    y += h + 20;
  }

  /// ثلاث بطاقات لأنواع البلوك.
  Future<void> productCards(SalesSummary sum, String fallback) async {
    const double gap = 16;
    const double w = (_contentW - gap * 2) / 3;
    const double h = 190;
    await ensure(h + 20);
    for (int i = 0; i < BlockProduct.all.length; i++) {
      final BlockProduct p = BlockProduct.all[i];
      final double x = _pageW - _margin - w - i * (w + gap);
      final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, w, h), const ui.Radius.circular(16));
      canvas.drawRRect(r, _fill(p.color.withAlpha(22)));
      canvas.drawRRect(
        r,
        ui.Paint()
          ..color = p.color.withAlpha(120)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawRect(ui.Rect.fromLTWH(x + 16, y, w - 32, 6), _fill(p.color));
      _tp(p.title, w - 32, size: 27, weight: FontWeight.w700, color: p.color, maxLines: 1)
          .paint(canvas, ui.Offset(x + 16, y + 16));
      _tp(formatPieces(sum.pieces[p.key] ?? 0), w - 32, size: 30, weight: FontWeight.w700, maxLines: 1)
          .paint(canvas, ui.Offset(x + 16, y + 56));
      _tp('القبض: ${joinMoney(sum.collectedBy[p.key] ?? <String, double>{}, fallback)}', w - 32,
              size: 20, color: AppColors.text, maxLines: 2)
          .paint(canvas, ui.Offset(x + 16, y + 102));
      _tp('الربح: ${joinMoney(sum.profitBy[p.key] ?? <String, double>{}, fallback)}', w - 32,
              size: 20, weight: FontWeight.w700, color: const Color(0xFF0E8A63), maxLines: 2)
          .paint(canvas, ui.Offset(x + 16, y + 140));
    }
    y += h + 22;
  }
}

// جدول المبيعات: # | الزبون والتاريخ | العدد | السعر / التكلفة | النقل | القبض | الربح
const List<double> _saleCols = <double>[50, 236, 120, 176, 156, 196, 194];
const List<String> _saleTitles = <String>['#', 'الزبون / التاريخ', 'العدد', 'سعر / تكلفة القطعة', 'النقل', 'القبض', 'الربح'];

// جدول الزبائن: # | الزبون | عدد البيعات | القطع | القبض | الربح
const List<double> _custCols = <double>[50, 300, 140, 170, 234, 234];
const List<String> _custTitles = <String>['#', 'الزبون', 'عدد البيعات', 'القطع', 'مجموع القبض', 'مجموع الربح'];

// جدول الإنتاج: النوع | الإنتاج | المبيع | الفرق
const List<double> _prodCols = <double>[330, 266, 266, 266];
const List<String> _prodTitles = <String>['النوع', 'الإنتاج خلال الفترة', 'المبيع خلال الفترة', 'الفرق'];

List<TextPainter> _saleCells(int i, Sale s) {
  final double w0 = _saleCols[0] - _cellPad * 2;
  String transport = '-';
  if (s.transportTotal > 0) {
    transport = '${formatMoney(s.transportTotal, s.currency)}\n${s.trips} نقلة - ${s.transportOnCustomer ? 'على الزبون' : 'على المكبس'}';
  }
  final bool loss = s.profit < 0;
  return <TextPainter>[
    _tp('$i', w0, size: 19, color: AppColors.muted, align: TextAlign.center),
    _tp('${s.customer}\n${formatDate(s.soldAt)}  ${formatTime(s.soldAt)}', _saleCols[1] - _cellPad * 2, size: 20, weight: FontWeight.w700),
    _tp(formatNumber(s.pieces.toDouble()), _saleCols[2] - _cellPad * 2, size: 21, weight: FontWeight.w700, align: TextAlign.center),
    _tp('${formatMoney(s.unitPrice, s.currency)}\n${formatMoney(s.unitCost, s.currency)}', _saleCols[3] - _cellPad * 2,
        size: 19, align: TextAlign.center),
    _tp(transport, _saleCols[4] - _cellPad * 2, size: 17, align: TextAlign.center),
    _tp(formatMoney(s.collected, s.currency), _saleCols[5] - _cellPad * 2,
        size: 21, weight: FontWeight.w700, align: TextAlign.center, color: AppColors.navy),
    _tp(formatMoney(s.profit, s.currency), _saleCols[6] - _cellPad * 2,
        size: 21, weight: FontWeight.w700, align: TextAlign.center,
        color: loss ? AppColors.danger : const Color(0xFF0E8A63)),
  ];
}

/// كشف PDF لجرد المبيعات (كل البيعات المعروضة).
Future<Uint8List> buildSalesReportPdf({
  required String periodLabel,
  required SalesSummary summary,
  required Map<String, int> production,
  required String fallbackCurrency,
}) async {
  final ui.Image? logo = await _loadLogo();
  final _Pages pages = _Pages(
    logo: logo,
    periodLabel: periodLabel,
    issuedAt: DateTime.now(),
    docTitle: 'جرد المبيعات والأرباح',
    shortTitle: 'جرد المبيعات',
  );
  pages.begin(firstPage: true);
  final String fb = fallbackCurrency;

  await pages.heading('ملخص المبيعات', trailing: periodLabel);
  pages.infoLine('عدد البيعات:', '${summary.sales.length}   •   مجموع القطع: ${formatPieces(summary.totalPieces)}');
  pages.y += 10;
  await pages.productCards(summary, fb);

  final List<(String, String, Color)> kv = <(String, String, Color)>[
    ('مجموع القبض', joinMoney(summary.collected, fb), AppColors.orange),
    ('تكلفة البلوك المباع', joinMoney(summary.cost, fb), Colors.white),
    if (summary.transportOnPlant.isNotEmpty) ('أجرة نقل على المكبس', joinMoney(summary.transportOnPlant, fb), Colors.white),
    if (summary.transportOnCustomer.isNotEmpty)
      ('أجرة نقل على الزبائن (ضمن القبض)', joinMoney(summary.transportOnCustomer, fb), Colors.white),
    ('صافي الربح', joinMoney(summary.profit, fb), const Color(0xFF5BE3B0)),
  ];
  await pages.keyValueBox(kv);

  // الإنتاج والمبيع
  if (production.isNotEmpty) {
    await pages.heading('الإنتاج والمبيع خلال الفترة');
    pages.tableHeader(_prodCols, _prodTitles, AppColors.navy);
    int i = 0;
    for (final BlockProduct p in BlockProduct.all) {
      i++;
      final int made = production[p.key] ?? 0;
      final int sold = summary.pieces[p.key] ?? 0;
      await pages.row(
        _prodCols,
        <TextPainter>[
          _tp(p.title, _prodCols[0] - _cellPad * 2, size: 22, weight: FontWeight.w700, color: p.color),
          _tp(formatPieces(made), _prodCols[1] - _cellPad * 2, size: 22, align: TextAlign.center),
          _tp(formatPieces(sold), _prodCols[2] - _cellPad * 2, size: 22, align: TextAlign.center),
          _tp(formatPieces(made - sold), _prodCols[3] - _cellPad * 2, size: 22, weight: FontWeight.w700,
              align: TextAlign.center, color: made - sold < 0 ? AppColors.danger : AppColors.navy),
        ],
        index: i,
        onNewPage: () async {
          pages.tableHeader(_prodCols, _prodTitles, AppColors.navy);
        },
      );
    }
    pages.y += 36;
  }

  // جدول لكل نوع
  for (final BlockProduct p in BlockProduct.all) {
    final List<Sale> list = summary.sales.where((Sale s) => s.product == p.key).toList()
      ..sort((Sale a, Sale b) => a.soldAt.compareTo(b.soldAt));
    if (list.isEmpty) continue;
    final SalesSummary sub = SalesSummary(list);
    final List<String> subLines = <String>[
      'القبض: ${joinMoney(sub.collected, fb)}',
      'الربح: ${joinMoney(sub.profit, fb)}',
    ];
    await pages.heading(p.title, color: p.color, trailing: '${list.length} بيعة  •  ${formatPieces(sub.totalPieces)}');
    pages.tableHeader(_saleCols, _saleTitles, p.color);
    int i = 0;
    for (final Sale s in list) {
      i++;
      await pages.row(
        _saleCols,
        _saleCells(i, s),
        index: i,
        reserveAfter: i == list.length ? 30.0 + subLines.length * 36 : 0,
        onNewPage: () async {
          await pages.heading('${p.title} (تابع)', color: p.color);
          pages.tableHeader(_saleCols, _saleTitles, p.color);
        },
      );
    }
    pages.totalRow('مجموع ${p.title}', subLines, p.color);
  }

  // مجموع كل زبون
  if (summary.sales.isNotEmpty) {
    final Map<String, List<Sale>> byCustomer = <String, List<Sale>>{};
    final Map<String, String> display = <String, String>{};
    for (final Sale s in summary.sales) {
      final String k = normalizeName(s.customer);
      display.putIfAbsent(k, () => s.customer);
      byCustomer.putIfAbsent(k, () => <Sale>[]).add(s);
    }
    final List<String> keys = byCustomer.keys.toList()
      ..sort((String a, String b) => byCustomer[b]!.length.compareTo(byCustomer[a]!.length));
    final List<String> totalLines = <String>[
      'القبض: ${joinMoney(summary.collected, fb)}',
      'الربح: ${joinMoney(summary.profit, fb)}',
    ];
    await pages.heading('مجموع كل زبون', trailing: '${keys.length} زبون');
    pages.tableHeader(_custCols, _custTitles, AppColors.navy);
    int i = 0;
    for (final String k in keys) {
      i++;
      final SalesSummary cs = SalesSummary(byCustomer[k]!);
      await pages.row(
        _custCols,
        <TextPainter>[
          _tp('$i', _custCols[0] - _cellPad * 2, size: 19, color: AppColors.muted, align: TextAlign.center),
          _tp(display[k]!, _custCols[1] - _cellPad * 2, size: 22, weight: FontWeight.w700),
          _tp('${cs.sales.length}', _custCols[2] - _cellPad * 2, size: 21, align: TextAlign.center),
          _tp(formatNumber(cs.totalPieces.toDouble()), _custCols[3] - _cellPad * 2, size: 21, align: TextAlign.center),
          _tp(moneyLines(cs.collected, fb).join('\n'), _custCols[4] - _cellPad * 2,
              size: 21, weight: FontWeight.w700, align: TextAlign.center, color: AppColors.navy),
          _tp(moneyLines(cs.profit, fb).join('\n'), _custCols[5] - _cellPad * 2,
              size: 21, weight: FontWeight.w700, align: TextAlign.center, color: const Color(0xFF0E8A63)),
        ],
        index: i,
        reserveAfter: i == keys.length ? 30.0 + totalLines.length * 36 : 0,
        onNewPage: () async {
          await pages.heading('مجموع كل زبون (تابع)');
          pages.tableHeader(_custCols, _custTitles, AppColors.navy);
        },
      );
    }
    pages.totalRow('المجموع', totalLines, AppColors.navy);
  }

  await pages.signatures();
  await pages.finish();
  logo?.dispose();
  return _assemble(pages, 'Makbas Alsahn sales report');
}

// جدول الفاتورة: # | الصنف | العدد | سعر الوحدة | المجموع
const List<double> _invCols = <double>[56, 420, 190, 222, 240];
const List<String> _invTitles = <String>['#', 'البيان', 'العدد', 'السعر', 'المجموع'];

/// PDF لبيعة واحدة: فاتورة للزبون، أو كشف داخلي فيه التكلفة والربح.
Future<Uint8List> buildSalePdf(Sale s, {required bool internal}) async {
  final ui.Image? logo = await _loadLogo();
  final BlockProduct p = BlockProduct.byKey(s.product);
  final String number = s.id == null ? '' : ' رقم ${s.id}';
  final _Pages pages = _Pages(
    logo: logo,
    periodLabel: formatDate(s.soldAt),
    issuedAt: DateTime.now(),
    docTitle: internal ? 'كشف بيعة (داخلي)$number' : 'فاتورة بيع$number',
    shortTitle: internal ? 'كشف بيعة' : 'فاتورة',
  );
  pages.begin(firstPage: true);
  final String cur = s.currency;

  // معلومات البيعة
  await pages.heading('معلومات البيعة');
  const double boxH = 150;
  final ui.RRect info = ui.RRect.fromRectAndRadius(
    ui.Rect.fromLTWH(_margin, pages.y, _contentW, boxH),
    const ui.Radius.circular(16),
  );
  pages.canvas.drawRRect(info, _fill(const Color(0xFFF5F7FB)));
  pages.canvas.drawRRect(
    info,
    ui.Paint()
      ..color = _grid
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  void kv(String k, String v, double x, double top) {
    _tp(k, _contentW / 2 - 50, size: 20, color: AppColors.muted).paint(pages.canvas, ui.Offset(x, top));
    _tp(v, _contentW / 2 - 50, size: 26, weight: FontWeight.w700, maxLines: 1)
        .paint(pages.canvas, ui.Offset(x, top + 28));
  }

  const double right = _margin + _contentW / 2 + 10;
  kv('اسم الزبون', s.customer, right, pages.y + 12);
  kv('تاريخ البيع / التسليم', formatDateTime(s.soldAt), _margin + 30, pages.y + 12);
  pages.y += boxH + 30;

  // البنود
  pages.tableHeader(_invCols, _invTitles, AppColors.navy);
  final List<List<String>> lines = <List<String>>[
    <String>[p.title, formatPieces(s.pieces), formatMoney(s.unitPrice, cur), formatMoney(s.saleTotal, cur)],
  ];
  if (s.transportTotal > 0 && (s.transportOnCustomer || internal)) {
    final String cap = s.truckCapacity > 0 ? ' (حمولة ${formatNumber(s.truckCapacity.toDouble())} قطعة)' : '';
    lines.add(<String>[
      'أجرة نقل$cap${internal ? (s.transportOnCustomer ? ' - على الزبون' : ' - على المكبس') : ''}',
      '${s.trips} نقلة',
      formatMoney(s.tripFee, cur),
      formatMoney(s.transportTotal, cur),
    ]);
  }
  int i = 0;
  for (final List<String> l in lines) {
    i++;
    await pages.row(
      _invCols,
      <TextPainter>[
        _tp('$i', _invCols[0] - _cellPad * 2, size: 20, color: AppColors.muted, align: TextAlign.center),
        _tp(l[0], _invCols[1] - _cellPad * 2, size: 23, weight: FontWeight.w700),
        _tp(l[1], _invCols[2] - _cellPad * 2, size: 22, align: TextAlign.center),
        _tp(l[2], _invCols[3] - _cellPad * 2, size: 22, align: TextAlign.center),
        _tp(l[3], _invCols[4] - _cellPad * 2, size: 23, weight: FontWeight.w700, align: TextAlign.center,
            color: AppColors.navy),
      ],
      index: i,
      onNewPage: () async {
          pages.tableHeader(_invCols, _invTitles, AppColors.navy);
        },
    );
  }
  pages.y += 30;

  final List<(String, String, Color)> totals = <(String, String, Color)>[
    if (!s.transportOnCustomer && s.transportTotal > 0 && !internal)
      ('النقل', 'على حساب المكبس', Colors.white),
    ('المبلغ المطلوب / المقبوض', formatMoney(s.collected, cur), AppColors.orange),
  ];
  await pages.keyValueBox(totals);

  final String notes = (s.notes ?? '').trim();
  if (notes.isNotEmpty) {
    await pages.ensure(80);
    pages.infoLine('ملاحظات:', notes);
    pages.y += 20;
  }

  if (internal) {
    await pages.heading('حساب الربح (داخلي)', color: const Color(0xFF0E8A63));
    await pages.keyValueBox(<(String, String, Color)>[
      ('قيمة البلوك (${formatNumber(s.pieces.toDouble())} × ${formatNumber(s.unitPrice)})', formatMoney(s.saleTotal, cur), Colors.white),
      ('التكلفة (${formatNumber(s.pieces.toDouble())} × ${formatNumber(s.unitCost)})', formatMoney(s.costTotal, cur), Colors.white),
      if (s.transportTotal > 0 && !s.transportOnCustomer) ('أجرة النقل على المكبس', formatMoney(s.transportTotal, cur), Colors.white),
      (s.profit < 0 ? 'خسارة' : 'صافي الربح', formatMoney(s.profit, cur),
          s.profit < 0 ? const Color(0xFFFF8A80) : const Color(0xFF5BE3B0)),
    ]);
  }

  await pages.signatures(titles: const <String>['توقيع البائع', 'توقيع المستلم (الزبون)']);
  await pages.finish();
  logo?.dispose();
  return _assemble(pages, 'Makbas Alsahn sale');
}
