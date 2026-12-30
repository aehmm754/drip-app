import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart' show PdfColor, PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;

import '../core/format.dart';
import '../theme.dart';

// الصفحات تُرسم بمحرك نصوص Flutter نفسه (لضمان اتصال الحروف العربية بشكل صحيح)،
// بدقة عالية، ثم تُضمَّن داخل ملف PDF بمقاس A4.

const double kPageW = 1240;
const double kPageH = 1754;
const double _renderScale = 1.6;
const double kMargin = 56;
const double kContentW = kPageW - kMargin * 2;
const double _footerH = 96;
const double kCellPad = 12;

const Color kZebra = Color(0xFFF5F7FB);
const Color kGrid = Color(0xFFDDE3EC);

TextPainter tp(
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
      style: TextStyle(fontFamily: 'Cairo', fontSize: size, fontWeight: weight, color: color, height: height),
    ),
    textDirection: TextDirection.rtl,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: maxLines == null ? null : '...',
  );
  painter.layout(minWidth: width, maxWidth: width);
  return painter;
}

ui.Paint fill(Color c) => ui.Paint()..color = c;

/// خلية جدول: نص بعرض العمود.
TextPainter cell(
  String text,
  double colWidth, {
  double size = 21,
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.text,
  TextAlign align = TextAlign.right,
}) {
  return tp(text, colWidth - kCellPad * 2, size: size, weight: weight, color: color, align: align);
}

/// محرك صفحات PDF.
class PdfPages {
  PdfPages({
    required this.logo,
    required this.periodLabel,
    required this.docTitle,
    required this.shortTitle,
    DateTime? issuedAt,
  }) : issuedAt = issuedAt ?? DateTime.now();

  final ui.Image? logo;
  final String periodLabel;
  final String docTitle;
  final String shortTitle;
  final DateTime issuedAt;

  final List<Uint8List> done = <Uint8List>[];
  late ui.PictureRecorder _recorder;
  late ui.Canvas canvas;
  double y = kMargin;

  double get bottom => kPageH - _footerH;

  void begin({required bool firstPage}) {
    _recorder = ui.PictureRecorder();
    canvas = ui.Canvas(_recorder);
    canvas.scale(_renderScale);
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, kPageW, kPageH), fill(Colors.white));
    if (firstPage) {
      _bigHeader();
    } else {
      _smallHeader();
    }
  }

  void _drawLogo(double x, double top, double size) {
    final ui.Image? img = logo;
    final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, top, size, size), ui.Radius.circular(size * 0.22));
    canvas.drawRRect(r.inflate(4), fill(Colors.white));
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
    const double h = 240;
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, kPageW, h), fill(AppColors.navy));
    canvas.drawRect(const ui.Rect.fromLTWH(0, h, kPageW, 10), fill(AppColors.orange));
    const double logoSize = 140;
    _drawLogo(kPageW - kMargin - logoSize, 50, logoSize);
    const double textW = kPageW - kMargin - logoSize - 36 - kMargin;
    tp('مكبس الصحن', textW, size: 60, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, const ui.Offset(kMargin, 40));
    tp(docTitle, textW, size: 30, weight: FontWeight.w600, color: AppColors.orange)
        .paint(canvas, const ui.Offset(kMargin, 128));
    tp('$periodLabel  •  تاريخ الإصدار: ${formatDateTime(issuedAt)}', textW, size: 21, color: const Color(0xCCFFFFFF))
        .paint(canvas, const ui.Offset(kMargin, 180));
    y = h + 10 + 34;
  }

  void _smallHeader() {
    const double h = 96;
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, kPageW, h), fill(AppColors.navy));
    canvas.drawRect(const ui.Rect.fromLTWH(0, h, kPageW, 6), fill(AppColors.orange));
    _drawLogo(kPageW - kMargin - 60, 18, 60);
    tp('مكبس الصحن', 400, size: 30, weight: FontWeight.w700, color: Colors.white)
        .paint(canvas, const ui.Offset(kPageW - kMargin - 60 - 24 - 400, 26));
    tp('$shortTitle - $periodLabel', 600, size: 22, color: const Color(0xCCFFFFFF), align: TextAlign.left)
        .paint(canvas, const ui.Offset(kMargin, 34));
    y = h + 6 + 30;
  }

  void _footer() {
    canvas.drawRect(ui.Rect.fromLTWH(kMargin, kPageH - 70, kContentW, 2), fill(kGrid));
    tp('مكبس الصحن  •  $shortTitle - $periodLabel', kContentW - 200, size: 19, color: AppColors.muted)
        .paint(canvas, ui.Offset(kMargin + 200, kPageH - 58));
  }

  Future<void> _end() async {
    final ui.Picture picture = _recorder.endRecording();
    final ui.Image image = await picture.toImage((kPageW * _renderScale).round(), (kPageH * _renderScale).round());
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data != null) done.add(data.buffer.asUint8List());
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
    if (y + h > bottom) await newPage();
  }

  Future<void> heading(String text, {Color color = AppColors.navy, String? trailing}) async {
    await ensure(150);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(kPageW - kMargin - 10, y + 4, 10, 44), const ui.Radius.circular(5)),
      fill(color),
    );
    final TextPainter t = tp(text, kContentW - 360, size: 33, weight: FontWeight.w700, color: color);
    t.paint(canvas, ui.Offset(kMargin + 360 - 24, y));
    if (trailing != null) {
      tp(trailing, 350, size: 21, color: AppColors.muted, align: TextAlign.left).paint(canvas, ui.Offset(kMargin, y + 12));
    }
    y += t.height + 16;
  }

  void infoLine(String text, {double size = 23, Color color = AppColors.text}) {
    final TextPainter t = tp(text, kContentW, size: size, color: color);
    t.paint(canvas, ui.Offset(kMargin, y));
    y += t.height + 4;
  }

  void tableHeader(List<double> cols, List<String> titles, Color color) {
    const double h = 56;
    canvas.drawRRect(
      ui.RRect.fromRectAndCorners(
        ui.Rect.fromLTWH(kMargin, y, kContentW, h),
        topLeft: const ui.Radius.circular(12),
        topRight: const ui.Radius.circular(12),
      ),
      fill(color),
    );
    double xr = kMargin + kContentW;
    for (int i = 0; i < cols.length; i++) {
      final double x = xr - cols[i];
      final TextPainter t = tp(titles[i], cols[i] - kCellPad * 2,
          size: 20, weight: FontWeight.w700, color: Colors.white, align: TextAlign.center, maxLines: 1);
      t.paint(canvas, ui.Offset(x + kCellPad, y + (h - t.height) / 2));
      xr = x;
    }
    y += h;
  }

  /// صف كامل (النص لا يُختصر)، مع انتقال لصفحة جديدة عند الحاجة.
  Future<void> row(
    List<double> cols,
    List<TextPainter> cells, {
    required int index,
    required Future<void> Function() onNewPage,
    double reserveAfter = 0,
  }) async {
    double h = 0;
    for (final TextPainter c in cells) {
      if (c.height > h) h = c.height;
    }
    h += 22;
    if (y + h + reserveAfter > bottom) {
      await newPage();
      await onNewPage();
    }
    canvas.drawRect(ui.Rect.fromLTWH(kMargin, y, kContentW, h), fill(index.isEven ? kZebra : Colors.white));
    final ui.Paint grid = fill(kGrid);
    canvas.drawRect(ui.Rect.fromLTWH(kMargin, y + h - 1.5, kContentW, 1.5), grid);
    canvas.drawRect(ui.Rect.fromLTWH(kMargin, y, 1.5, h), grid);
    canvas.drawRect(ui.Rect.fromLTWH(kMargin + kContentW - 1.5, y, 1.5, h), grid);
    double xr = kMargin + kContentW;
    for (int i = 0; i < cols.length; i++) {
      final double x = xr - cols[i];
      if (i > 0) canvas.drawRect(ui.Rect.fromLTWH(xr - 0.75, y, 1.5, h), grid);
      cells[i].paint(canvas, ui.Offset(x + kCellPad, y + 11));
      xr = x;
    }
    y += h;
  }

  void totalRow(String label, List<String> amounts, Color color) {
    final double h = 28.0 + amounts.length * 34;
    canvas.drawRRect(
      ui.RRect.fromRectAndCorners(
        ui.Rect.fromLTWH(kMargin, y, kContentW, h),
        bottomLeft: const ui.Radius.circular(12),
        bottomRight: const ui.Radius.circular(12),
      ),
      fill(color.withAlpha(36)),
    );
    canvas.drawRect(ui.Rect.fromLTWH(kMargin, y, kContentW, 3), fill(color));
    tp(label, kContentW / 2, size: 25, weight: FontWeight.w700, color: color)
        .paint(canvas, ui.Offset(kMargin + kContentW / 2 - 24, y + (h - 34) / 2));
    tp(amounts.join('\n'), kContentW / 2 - 40, size: 25, weight: FontWeight.w700, align: TextAlign.left)
        .paint(canvas, ui.Offset(kMargin + 24, y + 13));
    y += h + 34;
  }

  /// صندوق كحلي (عنوان ← قيمة) للمجاميع.
  Future<void> keyValueBox(List<(String, String, Color)> rows) async {
    const double lineH = 48;
    final double h = 26.0 + rows.length * lineH;
    await ensure(h + 14);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(kMargin, y, kContentW, h), const ui.Radius.circular(18)),
      fill(AppColors.navy),
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(kPageW - kMargin - 14, y + 16, 8, h - 32), const ui.Radius.circular(4)),
      fill(AppColors.orange),
    );
    double ly = y + 13;
    for (int i = 0; i < rows.length; i++) {
      final (String label, String value, Color color) = rows[i];
      final bool last = i == rows.length - 1;
      tp(label, kContentW / 2 - 40,
              size: last ? 28 : 24,
              weight: last ? FontWeight.w700 : FontWeight.w600,
              color: last ? Colors.white : const Color(0xDDFFFFFF),
              maxLines: 1)
          .paint(canvas, ui.Offset(kMargin + kContentW / 2, ly + (last ? 2 : 6)));
      tp(value, kContentW / 2 - 30, size: last ? 30 : 26, weight: FontWeight.w700, color: color, align: TextAlign.left, maxLines: 1)
          .paint(canvas, ui.Offset(kMargin + 30, ly + (last ? 0 : 4)));
      ly += lineH;
      if (!last) {
        canvas.drawRect(ui.Rect.fromLTWH(kMargin + 30, ly - 4, kContentW - 70, 1), fill(const Color(0x33FFFFFF)));
      }
    }
    y += h + 20;
  }

  /// بطاقات صغيرة جنب بعض (عنوان، قيمة، سطر صغير).
  Future<void> cards(List<(String, String, String, Color)> items, {int perRow = 3}) async {
    const double gap = 16;
    final double w = (kContentW - gap * (perRow - 1)) / perRow;
    const double h = 150;
    for (int start = 0; start < items.length; start += perRow) {
      await ensure(h + 18);
      for (int j = 0; j < perRow && start + j < items.length; j++) {
        final (String title, String value, String sub, Color color) = items[start + j];
        final double x = kPageW - kMargin - w - j * (w + gap);
        final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, w, h), const ui.Radius.circular(16));
        canvas.drawRRect(r, fill(color.withAlpha(20)));
        canvas.drawRRect(
          r,
          ui.Paint()
            ..color = color.withAlpha(110)
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawRect(ui.Rect.fromLTWH(x + 16, y, w - 32, 6), fill(color));
        tp(title, w - 32, size: 22, weight: FontWeight.w700, color: color, maxLines: 1).paint(canvas, ui.Offset(x + 16, y + 16));
        tp(value, w - 32, size: 26, weight: FontWeight.w700, maxLines: 2).paint(canvas, ui.Offset(x + 16, y + 52));
        if (sub.isNotEmpty) {
          tp(sub, w - 32, size: 18, color: AppColors.muted, maxLines: 1).paint(canvas, ui.Offset(x + 16, y + 112));
        }
      }
      y += h + 18;
    }
  }

  Future<void> signatures({List<String> titles = const <String>['توقيع المحاسب', 'توقيع صاحب المكبس']}) async {
    const double boxH = 140;
    await ensure(boxH + 70);
    y += 10;
    const double gap = 40;
    const double boxW = (kContentW - gap) / 2;
    for (int j = 0; j < 2; j++) {
      final double x = kPageW - kMargin - boxW - j * (boxW + gap);
      final ui.RRect r = ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, boxW, boxH), const ui.Radius.circular(16));
      canvas.drawRRect(
        r,
        ui.Paint()
          ..color = kGrid
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      tp(titles[j], boxW - 40, size: 23, weight: FontWeight.w700, color: AppColors.navy).paint(canvas, ui.Offset(x + 20, y + 14));
      canvas.drawRect(ui.Rect.fromLTWH(x + 30, y + 96, boxW - 60, 2), fill(AppColors.muted.withAlpha(120)));
      tp('الاسم والتوقيع', boxW - 40, size: 18, color: AppColors.muted).paint(canvas, ui.Offset(x + 20, y + 104));
    }
    y += boxH + 14;
    tp('التاريخ:  ____ / ____ / ________', kContentW, size: 23).paint(canvas, ui.Offset(kMargin, y));
    y += 44;
  }
}

Future<ui.Image?> loadLogo() async {
  try {
    final ByteData data = await rootBundle.load('assets/icon/app_icon.png');
    final ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final ui.FrameInfo frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    return null;
  }
}

/// يجمع صفحات الصور في ملف PDF مع ترقيم الصفحات.
Future<Uint8List> assemblePdf(PdfPages pages, String title) async {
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
            pw.Image(image, width: PdfPageFormat.a4.width, height: PdfPageFormat.a4.height, fit: pw.BoxFit.fill),
            pw.Positioned(
              left: 28,
              bottom: 22,
              child: pw.Text(pageLabel, style: pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF6B7280))),
            ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}
