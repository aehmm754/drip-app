import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;

import '../models/category.dart';
import '../models/payment.dart';
import '../theme.dart';
import 'format.dart';
import 'report_export.dart';

// ملاحظة: الصفحات تُرسم بمحرك نصوص Flutter نفسه (لضمان اتصال الحروف العربية بشكل صحيح)
// ثم تُضمَّن كصور داخل ملف PDF بمقاس A4.

const double _pageW = 1240;
const double _pageH = 1754;
const double _margin = 56;
const double _contentW = _pageW - _margin * 2;
const double _footerH = 90;
const double _cellPad = 10;

// أعمدة الجدول من اليمين إلى اليسار: # ، المستلم ، القسم ، التفاصيل ، التاريخ والوقت ، المبلغ
const List<double> _colW = <double>[56, 230, 130, 270, 232, 210];
const List<String> _colTitles = <String>['#', 'المستلم', 'القسم', 'التفاصيل', 'التاريخ والوقت', 'المبلغ'];

TextPainter _tp(
  String text,
  double width, {
  double size = 24,
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.text,
  TextAlign align = TextAlign.right,
  int maxLines = 1,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.3,
      ),
    ),
    textDirection: TextDirection.rtl,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: '...',
  );
  painter.layout(minWidth: width, maxWidth: width);
  return painter;
}

class _PdfPages {
  _PdfPages() {
    _begin();
  }

  final List<Uint8List> done = <Uint8List>[];
  late ui.PictureRecorder _recorder;
  late ui.Canvas canvas;
  double y = _margin;
  int pageNo = 0;

  void _begin() {
    pageNo++;
    _recorder = ui.PictureRecorder();
    canvas = ui.Canvas(_recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, _pageW, _pageH),
      ui.Paint()..color = Colors.white,
    );
    y = _margin;
  }

  void _footer() {
    final TextPainter t = _tp(
      'مكبس الصحن - صفحة $pageNo',
      _contentW,
      size: 20,
      color: AppColors.muted,
      align: TextAlign.center,
    );
    t.paint(canvas, ui.Offset(_margin, _pageH - 64));
  }

  Future<void> _end() async {
    final ui.Picture picture = _recorder.endRecording();
    final ui.Image image = await picture.toImage(_pageW.toInt(), _pageH.toInt());
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data != null) {
      done.add(data.buffer.asUint8List());
    }
  }

  Future<void> finish() async {
    _footer();
    await _end();
  }

  Future<void> _newPage() async {
    _footer();
    await _end();
    _begin();
  }

  void drawBanner(String title, String subtitle) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, _pageW, 190),
      ui.Paint()..color = AppColors.navy,
    );
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 190, _pageW, 8),
      ui.Paint()..color = AppColors.orange,
    );
    _tp(title, _contentW, size: 56, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, ui.Offset(_margin, 36));
    _tp(subtitle, _contentW, size: 28, color: const Color(0xCCFFFFFF))
        .paint(canvas, ui.Offset(_margin, 116));
    y = 230;
  }

  void _line(String text, {double size = 28, FontWeight weight = FontWeight.w400, Color color = AppColors.text}) {
    final TextPainter t = _tp(text, _contentW, size: size, weight: weight, color: color, maxLines: 2);
    t.paint(canvas, ui.Offset(_margin, y));
    y += t.height + 6;
  }

  void drawSummary(ReportSnapshot s) {
    _line('الفترة: ${s.periodLabel}', size: 32, weight: FontWeight.w700, color: AppColors.navy);
    if (s.filterLabel != null) {
      _line('الفلتر: ${s.filterLabel}', size: 24, color: AppColors.muted);
    }
    y += 14;

    for (final PaymentCategory cat in PaymentCategory.all) {
      final Map<String, double> totals = s.categoryTotals[cat.key] ?? <String, double>{};
      final String amount = moneyLines(totals, s.fallbackCurrency).join('  +  ');
      _summaryRow(
        title: cat.title,
        amount: amount,
        fill: cat.color.withAlpha(26),
        accent: cat.color,
        textColor: AppColors.text,
        height: 64,
      );
    }

    _summaryRow(
      title: 'المجموع الكلي',
      amount: moneyLines(s.grandTotals, s.fallbackCurrency).join('  +  '),
      fill: AppColors.navy,
      accent: AppColors.orange,
      textColor: Colors.white,
      height: 78,
    );

    if (s.filterLabel != null) {
      _summaryRow(
        title: 'مجموع النتائج المعروضة (${s.rows.length} دفعة)',
        amount: moneyLines(s.filteredTotals, s.fallbackCurrency).join('  +  '),
        fill: AppColors.orange.withAlpha(36),
        accent: AppColors.orange,
        textColor: AppColors.text,
        height: 70,
      );
    }
    y += 24;
  }

  void _summaryRow({
    required String title,
    required String amount,
    required Color fill,
    required Color accent,
    required Color textColor,
    required double height,
  }) {
    final ui.Rect rect = ui.Rect.fromLTWH(_margin, y, _contentW, height);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(rect, const ui.Radius.circular(14)),
      ui.Paint()..color = fill,
    );
    canvas.drawRect(
      ui.Rect.fromLTWH(_margin + _contentW - 10, y + 10, 10, height - 20),
      ui.Paint()..color = accent,
    );
    final double half = _contentW / 2;
    final TextPainter t1 = _tp(
      title,
      half - 36,
      size: 28,
      weight: FontWeight.w700,
      color: textColor,
      maxLines: 1,
    );
    final TextPainter t2 = _tp(
      amount,
      half - 24,
      size: 28,
      weight: FontWeight.w700,
      color: textColor,
      align: TextAlign.left,
      maxLines: 1,
    );
    t1.paint(canvas, ui.Offset(_margin + half + 12, y + (height - t1.height) / 2));
    t2.paint(canvas, ui.Offset(_margin + 24, y + (height - t2.height) / 2));
    y += height + 10;
  }

  void drawTableHeader() {
    const double h = 58;
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(_margin, y, _contentW, h),
        const ui.Radius.circular(10),
      ),
      ui.Paint()..color = AppColors.navyDark,
    );
    double xr = _margin + _contentW;
    for (int i = 0; i < _colW.length; i++) {
      final double x = xr - _colW[i];
      final TextPainter t = _tp(
        _colTitles[i],
        _colW[i] - _cellPad * 2,
        size: 23,
        weight: FontWeight.w700,
        color: Colors.white,
        align: TextAlign.center,
      );
      t.paint(canvas, ui.Offset(x + _cellPad, y + (h - t.height) / 2));
      xr = x;
    }
    y += h + 4;
  }

  Future<void> drawRow(int index, Payment p) async {
    final PaymentCategory cat = PaymentCategory.byKey(p.category);
    final String details = (p.details ?? '').trim();
    final List<TextPainter> cells = <TextPainter>[
      _tp('$index', _colW[0] - _cellPad * 2, size: 21, color: AppColors.muted, align: TextAlign.center),
      _tp(p.name, _colW[1] - _cellPad * 2, size: 23, weight: FontWeight.w700, maxLines: 2),
      _tp(cat.shortTitle, _colW[2] - _cellPad * 2,
          size: 21, weight: FontWeight.w600, color: cat.color, align: TextAlign.center),
      _tp(details.isEmpty ? '-' : details, _colW[3] - _cellPad * 2, size: 20, maxLines: 3),
      _tp('${formatDate(p.paidAt)}\n${formatTime(p.paidAt)}', _colW[4] - _cellPad * 2,
          size: 20, align: TextAlign.center, maxLines: 2),
      _tp(formatMoney(p.amount, p.currency), _colW[5] - _cellPad * 2,
          size: 21, weight: FontWeight.w700, align: TextAlign.center, maxLines: 2),
    ];

    double h = 0;
    for (final TextPainter c in cells) {
      if (c.height > h) h = c.height;
    }
    h += 22;

    if (y + h > _pageH - _footerH) {
      await _newPage();
      drawTableHeader();
    }

    if (index.isEven) {
      canvas.drawRect(
        ui.Rect.fromLTWH(_margin, y, _contentW, h),
        ui.Paint()..color = const Color(0xFFF4F6FA),
      );
    }
    canvas.drawRect(
      ui.Rect.fromLTWH(_margin, y + h - 1, _contentW, 1),
      ui.Paint()..color = AppColors.line,
    );
    canvas.drawRect(
      ui.Rect.fromLTWH(_margin + _contentW - 6, y, 6, h),
      ui.Paint()..color = cat.color,
    );

    double xr = _margin + _contentW;
    for (int i = 0; i < cells.length; i++) {
      final double x = xr - _colW[i];
      cells[i].paint(canvas, ui.Offset(x + _cellPad, y + 11));
      xr = x;
    }
    y += h;
  }

  void drawNote(String text) {
    _line(text, size: 26, color: AppColors.muted);
  }
}

/// يبني ملف PDF (بمقاس A4) لكشف الجرد.
Future<Uint8List> buildReportPdf(ReportSnapshot s) async {
  final _PdfPages pages = _PdfPages();
  pages.drawBanner('كشف الجرد', 'مكبس الصحن - تسجيل المصاريف والدفعات');
  pages.drawSummary(s);
  if (s.rows.isEmpty) {
    pages.drawNote('لا توجد دفعات ضمن هذه الفلاتر.');
  } else {
    pages.drawTableHeader();
    int i = 0;
    for (final Payment p in s.rows) {
      i++;
      await pages.drawRow(i, p);
    }
  }
  await pages.finish();

  final pw.Document doc = pw.Document();
  for (final Uint8List png in pages.done) {
    final pw.MemoryImage image = pw.MemoryImage(png);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) => pw.Image(
          image,
          width: PdfPageFormat.a4.width,
          height: PdfPageFormat.a4.height,
          fit: pw.BoxFit.fill,
        ),
      ),
    );
  }
  return doc.save();
}
