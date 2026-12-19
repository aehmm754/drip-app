import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'cart_screen.dart';

/// زر «أضف إلى السلة» من أي مكان: إذا المنتج إله ألوان/أوزان بيفتح صفحة المنتج
void quickAdd(BuildContext context, Product p) {
  final app = AppScope.read(context);
  final r = app.addToCart(p.id);
  if (r.needsChoice) {
    openProduct(context, p);
  } else if (r.ok) {
    showAdded(context, r);
  } else if (r.message.isNotEmpty) {
    showToast(r.message);
  }
}

Future<void> openProduct(BuildContext context, Product p) {
  return showDripSheet(context, ProductSheet(product: p));
}

Future<void> showAdded(BuildContext context, AddResult r) {
  return showDripSheet(context, AddedSheet(result: r));
}

class ProductSheet extends StatefulWidget {
  final Product product;
  const ProductSheet({super.key, required this.product});
  @override
  State<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<ProductSheet> {
  String color = '';
  WeightOption? weight;
  int imgIdx = 0;

  Product get p => widget.product;

  @override
  void initState() {
    super.initState();
    final cs = p.colors;
    if (cs.isNotEmpty) {
      color = (cs.where((c) => c.stock > 0).firstOrNull ?? cs.first).name;
    }
    final ws = p.options;
    if (ws.isNotEmpty) weight = ws.where((w) => p.optionStock(w) > 0).firstOrNull ?? ws.first;
  }

  void _selectSize(String size) {
    final cur = weight;
    final cands = p.options.where((w) => w.size == size).toList();
    if (cands.isEmpty) return;
    setState(() {
      weight = cands.where((w) => w.count == (cur?.count ?? '') && p.optionStock(w) > 0).firstOrNull ??
          cands.where((w) => p.optionStock(w) > 0).firstOrNull ??
          cands.first;
    });
  }

  void _selectCount(String count) {
    final cur = weight;
    final m = p.options.where((w) => w.size == (cur?.size ?? '') && w.count == count).firstOrNull;
    if (m != null) setState(() => weight = m);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cat = app.categoryById(p.categoryId);
    final imgs = p.images;
    final ws = p.options;
    final price = weight != null && weight!.price > 0 ? weight!.price : p.price;
    final stock = p.effectiveStock(color, weight?.label ?? '');
    final mq = MediaQuery.of(context);

    Widget chip(String label, bool active, bool out, VoidCallback? onTap, {Color? dot}) {
      return Opacity(
        opacity: onTap == null ? .3 : (out ? .5 : 1.0),
        child: Material(
          color: active ? DripColors.brandSoft : Colors.white,
          shape: StadiumBorder(side: BorderSide(color: active ? DripColors.brand : DripColors.stone200, width: 2)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (dot != null) ...[
                  Container(width: 14, height: 14, decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: DripColors.stone300))),
                  const SizedBox(width: 6),
                ],
                Text('$label${out ? ' (نفد)' : ''}', style: ts(12, w8, active ? DripColors.brand : DripColors.stone700)),
              ]),
            ),
          ),
        ),
      );
    }

    final colorChips = p.colors
        .map((c) => chip(c.name, color == c.name, c.stock <= 0, () => setState(() => color = c.name), dot: hexColor(c.hex)))
        .toList();

    Widget weightsBlock = const SizedBox.shrink();
    if (ws.isNotEmpty) {
      final cur = weight ?? ws.first;
      if (ws.any((w) => w.size.isNotEmpty || w.count.isNotEmpty)) {
        final sizes = ws.map((w) => w.size).where((s) => s.isNotEmpty).toSet().toList();
        final counts = ws.map((w) => w.count).where((s) => s.isNotEmpty).toSet().toList();
        weightsBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [TextSpan(text: 'اختر المقاس والعدد: '), TextSpan(text: cur.label, style: ts(13, w9, DripColors.brand))]), style: ts(13, w8)),
          if (sizes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('المقاس', style: ts(11, w7, DripColors.stone500)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in sizes)
                chip(s, cur.size == s, !ws.any((w) => w.size == s && p.optionStock(w) > 0), () => _selectSize(s)),
            ]),
          ],
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('العدد', style: ts(11, w7, DripColors.stone500)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in counts)
                Builder(builder: (_) {
                  final m = ws.where((w) => w.size == cur.size && w.count == c).firstOrNull;
                  return chip(c, cur.count == c, m != null && p.optionStock(m) <= 0, m == null ? null : () => _selectCount(c));
                }),
            ]),
          ],
        ]);
      } else {
        weightsBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [TextSpan(text: 'اختر الوزن: '), TextSpan(text: cur.label, style: ts(13, w9, DripColors.brand))]), style: ts(13, w8)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final w in ws) chip(w.label, cur.label == w.label, p.optionStock(w) <= 0, () => setState(() => weight = w)),
          ]),
        ]);
      }
    }

    return Container(
      constraints: BoxConstraints(maxHeight: mq.size.height * .92),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Stack(children: [
                Container(
                  width: double.infinity,
                  height: mq.size.width * .82,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(22)),
                  child: imgs.length > 1
                      ? PageView.builder(
                          itemCount: imgs.length,
                          onPageChanged: (i) => setState(() => imgIdx = i),
                          itemBuilder: (_, i) => Padding(padding: const EdgeInsets.all(18), child: NetImage(imgs[i])),
                        )
                      : Padding(padding: const EdgeInsets.all(18), child: NetImage(imgs.isEmpty ? '' : imgs.first)),
                ),
                Positioned(top: 22, left: 22, child: RoundIconButton(Lu.x, onTap: () => Navigator.pop(context), bg: Colors.white, size: 38, iconSize: 18, shadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8)])),
                if (p.brand.isNotEmpty) Positioned(top: 26, right: 24, child: Chip2(p.brand, bg: DripColors.stone900, fg: Colors.white, size: 11)),
                if (imgs.length > 1)
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < imgs.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == imgIdx ? 18.0 : 7.0,
                          height: 7,
                          decoration: BoxDecoration(color: i == imgIdx ? DripColors.brand : DripColors.stone300, borderRadius: BorderRadius.circular(9)),
                        ),
                    ]),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cat?.name ?? 'Drip', style: ts(12, w8, DripColors.brand)),
                  const SizedBox(height: 4),
                  Text(p.name, style: ts(20, w9, DripColors.stone900, 1.35)),
                  const SizedBox(height: 8),
                  Text(p.desc.isEmpty ? 'أداة قهوة مختصة عالية الجودة من متجر Drip.' : p.desc, style: ts(13.5, FontWeight.w500, DripColors.stone600, 1.75)),
                  if (colorChips.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text.rich(TextSpan(children: [TextSpan(text: 'اختر اللون: '), TextSpan(text: color, style: ts(13, w9, DripColors.brand))]), style: ts(13, w8)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: colorChips),
                  ],
                  if (ws.isNotEmpty) ...[const SizedBox(height: 16), weightsBlock],
                  const SizedBox(height: 18),
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(
                      child: Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
                        Text(fmtUSDText(price), style: ts(26, w9, DripColors.brand, 1.1)),
                        if (ws.isEmpty && p.hasDiscount)
                          Text(fmtUSDText(p.oldPrice), style: ts(14, FontWeight.w500, DripColors.stone400, 1.6).copyWith(decoration: TextDecoration.lineThrough)),
                        if (app.fmtSYP(price).isNotEmpty) Text(app.fmtSYP(price), style: ts(13, w7, DripColors.stone500, 1.7)),
                      ]),
                    ),
                    Chip2(stock > 0 ? 'متوفر في المخزون' : 'نفدت الكمية',
                        bg: stock > 0 ? DripColors.emerald50 : DripColors.red50, fg: stock > 0 ? DripColors.emerald700 : DripColors.red600, size: 12),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + mq.padding.bottom),
          child: Pill('أضف إلى السلة',
              icon: Lu.shoppingBag,
              height: 52,
              fontSize: 15,
              shadow: const [BoxShadow(color: Color(0x559A3815), blurRadius: 18, offset: Offset(0, 8))],
              onTap: stock <= 0
                  ? null
                  : () {
                      final r = app.addToCart(p.id, withOptions: true, color: color, weight: weight?.label ?? '');
                      if (r.ok) {
                        final nav = Navigator.of(context);
                        nav.pop();
                        showAdded(nav.context, r);
                      } else if (r.message.isNotEmpty) {
                        showToast(r.message);
                      }
                    }),
        ),
      ]),
    );
  }
}

class AddedSheet extends StatelessWidget {
  final AddResult result;
  const AddedSheet({super.key, required this.result});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = app.totals;
    final syp = app.fmtSYP(result.price);
    final mq = MediaQuery.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 16 + mq.padding.bottom),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: DripColors.emerald100, shape: BoxShape.circle),
            child: const Center(child: LIcon(Lu.check, size: 17, color: DripColors.emerald700)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text('تمت إضافة القطعة إلى السلة', style: ts(14, w9, DripColors.emerald800))),
          RoundIconButton(Lu.x, onTap: () => Navigator.pop(context), bg: DripColors.stone100, size: 34, iconSize: 17),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(18), border: Border.all(color: DripColors.stone200)),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(width: 64, height: 64, color: Colors.white, padding: const EdgeInsets.all(4), child: NetImage(result.image)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(result.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13.5, w8)),
                const SizedBox(height: 3),
                Text(syp.isNotEmpty ? '${fmtUSDText(result.price)} • $syp' : fmtUSDText(result.price), style: ts(13, w9, DripColors.brand)),
                Text('في السلة: ${t.items} (${fmtUSDText(t.subtotal)})', style: ts(11, w7, DripColors.stone500)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Pill('إتمام الطلب الآن', icon: Lu.shoppingBag, onTap: () {
          final nav = Navigator.of(context);
          nav.pop();
          nav.push(MaterialPageRoute(builder: (_) => const CartScreen(startCheckout: true)));
        }),
        const SizedBox(height: 8),
        Pill('متابعة التسوق', bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone300), onTap: () => Navigator.pop(context)),
      ]),
    );
  }
}
