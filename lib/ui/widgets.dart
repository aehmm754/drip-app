import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'icons.dart';

TextStyle ts(double size, [FontWeight w = FontWeight.w700, Color c = DripColors.stone900, double? h]) =>
    TextStyle(fontFamily: 'Cairo', fontSize: size, fontWeight: w, color: c, height: h);

const w6 = FontWeight.w600, w7 = FontWeight.w700, w8 = FontWeight.w800, w9 = FontWeight.w900;

Color hexColor(String hex, [Color fallback = DripColors.stone900]) {
  final s = hex.trim();
  if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return fallback;
  return Color(int.parse('FF${s.substring(1)}', radix: 16));
}

Future<void> openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    showToast('تعذّر فتح الرابط');
  }
}

final Map<String, Uint8List> _dataUrlCache = {};
Uint8List? decodeDataUrl(String s) {
  if (_dataUrlCache.containsKey(s)) return _dataUrlCache[s];
  try {
    final i = s.indexOf('base64,');
    if (i < 0) return null;
    final bytes = base64Decode(s.substring(i + 7));
    _dataUrlCache[s] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// صورة من النت مع مكان فارغ لطيف أثناء التحميل
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  final String fallbackAsset;
  final Alignment alignment;
  const NetImage(this.url,
      {super.key, this.fit = BoxFit.contain, this.width, this.height, this.fallbackAsset = 'assets/images/img-1031.webp', this.alignment = Alignment.center});

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Image.asset(fallbackAsset, fit: fit, width: width, height: height, alignment: alignment);
    if (url.isEmpty) return fallback();
    if (url.startsWith('data:image/')) {
      final b = decodeDataUrl(url);
      return b == null ? fallback() : Image.memory(b, fit: fit, width: width, height: height, alignment: alignment, gaplessPlayback: true);
    }
    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      gaplessPlayback: true,
      frameBuilder: (ctx, child, frame, sync) {
        if (sync) return child;
        return AnimatedOpacity(opacity: frame == null ? 0.0 : 1.0, duration: const Duration(milliseconds: 250), child: child);
      },
      errorBuilder: (ctx, e, s) => fallback(),
    );
  }
}

class LIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;
  const LIcon(this.icon, {super.key, this.size = 20, this.color});
  @override
  Widget build(BuildContext context) => Icon(icon, size: size, color: color ?? IconTheme.of(context).color);
}

/// زر بشكل كبسولة
class Pill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color bg, fg;
  final IconData? icon;
  final bool iconAfter;
  final double height;
  final double fontSize;
  final BorderSide? border;
  final bool expand;
  final bool loading;
  final List<BoxShadow>? shadow;
  const Pill(this.label,
      {super.key,
      this.onTap,
      this.bg = DripColors.brand,
      this.fg = Colors.white,
      this.icon,
      this.iconAfter = false,
      this.height = 48,
      this.fontSize = 14,
      this.border,
      this.expand = true,
      this.loading = false,
      this.shadow});

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null || loading;
    final children = <Widget>[
      if (loading) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg)),
      if (!loading && icon != null && !iconAfter) LIcon(icon!, size: fontSize + 3, color: fg),
      if (!loading) Flexible(child: Text(label, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(fontSize, w8, fg))),
      if (!loading && icon != null && iconAfter) LIcon(icon!, size: fontSize + 2, color: fg),
    ];
    return Opacity(
      opacity: onTap == null && !loading ? 0.6 : 1.0,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: border ?? BorderSide.none),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: disabled ? null : onTap,
          child: Container(
            height: height,
            width: expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: shadow == null ? null : ShapeDecoration(shape: const StadiumBorder(), shadows: shadow),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), children[i]]],
            ),
          ),
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color bg, fg;
  final double size, iconSize;
  final int? badge;
  final List<BoxShadow>? shadow;
  const RoundIconButton(this.icon,
      {super.key, required this.onTap, this.bg = Colors.transparent, this.fg = DripColors.stone800, this.size = 40, this.iconSize = 21, this.badge, this.shadow});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Container(
                decoration: shadow == null ? null : BoxDecoration(shape: BoxShape.circle, boxShadow: shadow),
                child: Center(child: LIcon(icon, size: iconSize, color: fg)),
              ),
            ),
          ),
        ),
        if (badge != null && badge! > 0)
          Positioned(
            top: 1,
            left: 1,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(9)),
              alignment: Alignment.center,
              child: Text('$badge', style: ts(10, w8, Colors.white, 1.1)),
            ),
          ),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const SectionTitle(this.title, {super.key, this.subtitle});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(title, textAlign: TextAlign.center, style: ts(22, w9)),
      const SizedBox(height: 6),
      Container(width: 48, height: 4, decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(4))),
      if (subtitle != null) ...[
        const SizedBox(height: 8),
        Text(subtitle!, textAlign: TextAlign.center, style: ts(13, FontWeight.w400, DripColors.stone500)),
      ],
    ]);
  }
}

class Chip2 extends StatelessWidget {
  final String text;
  final Color bg, fg;
  final double size;
  final IconData? icon;
  final BorderSide? border;
  const Chip2(this.text, {super.key, this.bg = DripColors.stone100, this.fg = DripColors.stone700, this.size = 10.5, this.icon, this.border});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: size * .8, vertical: size * .25),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: border == null ? null : Border.fromBorderSide(border!)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[LIcon(icon!, size: size + 3, color: fg), const SizedBox(width: 4)],
        Text(text, style: ts(size, w8, fg, 1.4)),
      ]),
    );
  }
}

class Card2 extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final Color borderColor;
  const Card2({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.radius = 24, this.borderColor = const Color(0xB3E7E5E4)});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: child,
    );
  }
}

InputDecoration fieldDeco(String hint, {Widget? prefix, bool dense = false}) => InputDecoration(
      hintText: hint,
      hintStyle: ts(dense ? 12.5 : 14, FontWeight.w400, DripColors.stone400),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      prefixIcon: prefix,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: dense ? 11.0 : 13.0),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: DripColors.stone200)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: DripColors.stone500)),
      disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: DripColors.stone200)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: DripColors.stone200)),
    );

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(text, style: ts(12, w7, DripColors.stone600)),
      );
}

/// اختيار بشكل كرت (التوصيل، الدفع ...)
class ChoiceCard extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String title;
  final String? sub;
  final double titleSize;
  final double radius;
  final EdgeInsets padding;
  const ChoiceCard({super.key, required this.selected, required this.onTap, this.icon, required this.title, this.sub, this.titleSize = 15, this.radius = 16, this.padding = const EdgeInsets.all(12)});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DripColors.brandSoft : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: BorderSide(color: selected ? DripColors.brand : DripColors.stone200, width: 2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (icon != null) ...[LIcon(icon!, size: 19, color: DripColors.brand), const SizedBox(width: 7)],
              Expanded(child: Text(title, style: ts(titleSize, w9, DripColors.stone900, 1.25))),
            ]),
            if (sub != null && sub!.isNotEmpty) ...[const SizedBox(height: 2), Text(sub!, style: ts(11, FontWeight.w500, DripColors.stone500))],
          ]),
        ),
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback? onPlus, onMinus;
  final bool trashAtOne;
  const QtyStepper({super.key, required this.qty, this.onPlus, this.onMinus, this.trashAtOne = false});
  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, VoidCallback? f) => InkWell(
          onTap: f,
          customBorder: const CircleBorder(),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 2)]),
            child: Center(child: LIcon(i, size: 14, color: f == null ? DripColors.stone300 : DripColors.stone800)),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: DripColors.stone100, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b(Lu.plus, onPlus),
        SizedBox(width: 26, child: Text('$qty', textAlign: TextAlign.center, style: ts(13, w9))),
        b(trashAtOne && qty == 1 ? Lu.trash2 : Lu.minus, onMinus),
      ]),
    );
  }
}

/// كرت المنتج — نفس كرت الموقع
class ProductCard extends StatelessWidget {
  final Product p;
  final double? width;
  final void Function(Product) onOpen;
  final void Function(Product) onAdd;
  const ProductCard({super.key, required this.p, this.width, required this.onOpen, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final fav = app.isFav(p.id);
    final out = p.effectiveStock() <= 0;
    final syp = app.fmtSYP(p.price);
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x389A3815), width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              color: const Color(0xB3FAFAF9),
              child: Stack(children: [
                Positioned.fill(
                  child: GestureDetector(onTap: () => onOpen(p), child: Padding(padding: const EdgeInsets.all(8), child: NetImage(p.image))),
                ),
                if (p.hasDiscount)
                  Positioned(top: 8, right: 8, child: Chip2('-${p.discountPct}%', bg: DripColors.brand, fg: Colors.white, size: 10)),
                if (p.brand.isNotEmpty)
                  Positioned(
                      top: 8,
                      left: 8,
                      child: Chip2(p.brand, bg: const Color(0xE6FFFFFF), fg: DripColors.stone500, size: 10, border: const BorderSide(color: DripColors.stone100))),
                if (p.image2.isNotEmpty)
                  Positioned(
                      bottom: 8,
                      right: 8,
                      child: Chip2('2 صور', bg: const Color(0xE6FFFFFF), fg: DripColors.stone600, size: 10, border: const BorderSide(color: DripColors.stone100))),
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Column(children: [
                    _miniBtn(Lu.heart, fav ? DripColors.brand : DripColors.stone500, () => app.toggleFav(p.id)),
                    const SizedBox(height: 6),
                    _miniBtn(Lu.eye, DripColors.stone500, () => onOpen(p)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => onOpen(p),
          child: SizedBox(
            height: 40,
            child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, w7, DripColors.stone900, 1.45)),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
          Text(fmtUSDText(p.price), style: ts(16, w9, DripColors.brand, 1.2)),
          if (p.hasDiscount) Text(fmtUSDText(p.oldPrice), style: ts(12, FontWeight.w500, DripColors.stone400, 1.5).copyWith(decoration: TextDecoration.lineThrough)),
        ]),
        SizedBox(height: 18, child: Text(syp, style: ts(11, w7, DripColors.stone500))),
        const Spacer(),
        const SizedBox(height: 8),
        Pill(out ? 'نفدت الكمية' : '+ أضف إلى السلة',
            height: 38,
            fontSize: 12,
            bg: out ? DripColors.stone200 : DripColors.brand,
            fg: out ? DripColors.stone500 : Colors.white,
            onTap: out ? null : () => onAdd(p)),
      ]),
    );
  }

  Widget _miniBtn(IconData i, Color c, VoidCallback f) => Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: DripColors.stone100)),
        elevation: 1.5,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: f,
          child: SizedBox(width: 32, height: 32, child: Center(child: LIcon(i, size: 16, color: c))),
        ),
      );
}

String fmtUSDText(num v) {
  final n = v.toDouble();
  if (n == n.roundToDouble()) return '\$${n.toInt()}';
  return '\$${n.toStringAsFixed(2)}';
}

/// خلفية الزخرفة (pattern.webp)
class PatternDeco extends StatelessWidget {
  final double size;
  final double opacity;
  final bool white;
  const PatternDeco({super.key, this.size = 150, this.opacity = .1, this.white = false});
  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset('assets/images/pattern.webp', width: size, height: size);
    if (white) img = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: img);
    return IgnorePointer(child: Opacity(opacity: opacity, child: img));
  }
}

Future<T?> showDripSheet<T>(BuildContext context, Widget child, {bool full = false}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C000000),
    builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: child),
  );
}

class SheetFrame extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget body;
  final Widget? footer;
  final double maxHeightFactor;
  const SheetFrame({super.key, required this.title, this.sub, required this.body, this.footer, this.maxHeightFactor = .9});
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: mq.size.height * maxHeightFactor),
        decoration: const BoxDecoration(color: Color(0xFFFAF8F6), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: DripColors.stone300, borderRadius: BorderRadius.circular(4))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: ts(18, w9)),
                  if (sub != null && sub!.isNotEmpty) Text(sub!, style: ts(11.5, w7, DripColors.stone500)),
                ]),
              ),
              RoundIconButton(Lu.x, onTap: () => Navigator.of(context).maybePop(), bg: DripColors.stone100, size: 36, iconSize: 18),
            ]),
          ),
          Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: body)),
          if (footer != null)
            Container(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + mq.padding.bottom),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: DripColors.stone100))),
              child: footer,
            ),
        ]),
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: ts(13, w7, DripColors.stone400))),
      );
}

class InfoBox extends StatelessWidget {
  final String text;
  final Color bg, border, fg;
  final IconData? icon;
  const InfoBox(this.text, {super.key, this.bg = DripColors.amber50, this.border = DripColors.amber200, this.fg = DripColors.amber900, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: bg, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[Padding(padding: const EdgeInsets.only(top: 2), child: LIcon(icon!, size: 16, color: fg)), const SizedBox(width: 8)],
          Expanded(child: Text(text, style: ts(11.5, w7, fg, 1.6))),
        ]),
      );
}
