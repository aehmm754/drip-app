import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'product_sheet.dart';

IconData kbIcon(String role) {
  switch (role) {
    case 'dripper':
      return Lu.filter;
    case 'grinder':
      return Lu.disc;
    case 'scale':
      return Lu.scale;
    case 'server':
      return Lu.beaker;
    case 'kettle':
      return Lu.droplets;
  }
  return Lu.package;
}

class _Slot {
  final double left, bottom, width, height;
  final int z;
  const _Slot(this.left, this.bottom, this.width, this.height, this.z);
}

const _slots = {
  'grinder': _Slot(1, 18, 32, 60, 3),
  'dripper': _Slot(32, 40, 36, 48, 2),
  'server': _Slot(34, 5, 32, 40, 5),
  'kettle': _Slot(67, 31, 33, 50, 2),
  'scale': _Slot(70, 2, 30, 29, 4),
};

class _Ped {
  final double left, width, h;
  final int z;
  const _Ped(this.left, this.width, this.h, this.z);
}

const _peds = {
  'grinder': _Ped(3, 28, 18, 2),
  'dripper': _Ped(35, 30, 40, 1),
  'server': _Ped(38, 24, 5, 4),
  'kettle': _Ped(70, 27, 31, 1),
  'scale': _Ped(73, 24, 3, 3),
};

/// قسم «جهّز بكج التقطير على ذوقك» بالصفحة الرئيسية
class KitSection extends StatelessWidget {
  const KitSection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final steps = app.kbAvailableSteps;
    if (!steps.any((s) => s.role == app.kbActive) && steps.isNotEmpty) app.kbActive = steps.first.role;
    final next = steps.where((s) => !app.kbSelComplete(s.role)).firstOrNull;
    final t = app.kbTotals();
    final ready = app.kbReady;
    final missing = steps.where((s) => !app.kbSelComplete(s.role)).map((s) => s.label).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: DripColors.cream, borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xB3E7E5E4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 3)]),
            child: KitStage(steps: steps, ready: ready),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Chip2('خصم ${app.kbPercentLabel}% على البكج كامل',
                icon: Lu.badgePercent, bg: Colors.white, fg: DripColors.brand, size: 12, border: const BorderSide(color: DripColors.kbBorder)),
          ),
          const SizedBox(height: 10),
          Text('جهّز بكج التقطير على ذوقك', style: ts(24, w9)),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'اختار كل قطعة بنفسك. ', style: ts(14, w8, DripColors.brand, 1.7)),
              TextSpan(text: 'قمعك، مطحنتك، ميزانك، السيرفر وإبريق الصب — وكل قطعة بتختارها بتنضاف لصورة البكج.'),
            ]),
            style: ts(14, FontWeight.w400, DripColors.stone600, 1.7),
          ),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.35,
            children: [
              for (var i = 0; i < AppState.kbSteps.length; i++) _StepCard(step: AppState.kbSteps[i], index: i, available: steps.any((s) => s.role == AppState.kbSteps[i].role)),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 16),
            Material(
              color: DripColors.brand,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => openKitWheel(context, next.role),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x669A3815), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -14)]),
                  child: Row(children: [
                    LIcon(kbIcon(next.role), size: 20, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(child: Text(next.pick, style: ts(14, w8, Colors.white))),
                    Text('${app.kbProducts(next.role).length} خيارات', style: ts(11, w7, const Color(0xCCFFFFFF))),
                    const SizedBox(width: 8),
                    const LIcon(Lu.arrowLeft, size: 16, color: Colors.white),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2)]),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text('مجموع القطع', style: ts(13, FontWeight.w500, DripColors.stone600))),
                Text(app.money(t.sum), style: ts(13, FontWeight.w500, DripColors.stone600).copyWith(decoration: ready ? TextDecoration.lineThrough : null)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Text('خصم البكج ${app.kbPercentLabel}%', style: ts(13, w8, DripColors.emerald700))),
                Text(ready ? '-${app.money(t.disc)}' : 'عند اكتمال البكج', style: ts(13, w8, DripColors.emerald700)),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: CustomPaint(size: const Size(double.infinity, 1), painter: _DashLine()),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Text('سعر البكج', style: ts(14, w9))),
                if (!app.isLocalSypMode && app.fmtSYP(ready ? t.total : t.sum).isNotEmpty) ...[
                  Text(app.fmtSYP(ready ? t.total : t.sum), style: ts(12, w7, DripColors.stone500)),
                  const SizedBox(width: 8),
                ],
                Text(app.money(ready ? t.total : t.sum), style: ts(20, w9, DripColors.brand, 1.2)),
              ]),
              const SizedBox(height: 12),
              Pill(ready ? 'أضف البكج إلى السلة' : 'باقي تختار: ${missing.join('، ')}',
                  height: 46,
                  icon: ready ? Lu.arrowLeft : null,
                  iconAfter: true,
                  bg: ready ? DripColors.brand : DripColors.stone200,
                  fg: ready ? Colors.white : DripColors.stone500,
                  onTap: ready
                      ? () {
                          final r = app.kbAddToCart();
                          if (r.ok) {
                            showAdded(context, r);
                          } else {
                            showToast(r.message);
                          }
                        }
                      : null),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DashLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFE7DDD6)
      ..strokeWidth = 1;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 4, size.width), 0), p);
      x += 7;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StepCard extends StatelessWidget {
  final KitStep step;
  final int index;
  final bool available;
  const _StepCard({required this.step, required this.index, required this.available});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!available) {
      return Opacity(
        opacity: .55,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            _num(Text('${index + 1}', style: ts(13, w9, DripColors.brand)), false),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(step.label, style: ts(13, w8)),
                Text('قريباً', style: ts(11, FontWeight.w500, DripColors.stone500)),
              ]),
            ),
          ]),
        ),
      );
    }
    final p = app.kbSelProduct(step.role);
    final ok = app.kbSelComplete(step.role);
    final sel = app.kbSel[step.role];
    final on = app.kbActive == step.role;
    final sub = p == null ? 'اضغط للاختيار' : [p.name, sel?.color ?? '', sel?.weight ?? ''].where((e) => e.isNotEmpty).join(' — ');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? DripColors.brand : Colors.transparent, width: 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openKitWheel(context, step.role),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(children: [
            _num(LIcon(ok ? Lu.check : Lu.plus, size: 16, color: ok ? Colors.white : DripColors.brand), ok),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(p != null ? step.label : 'أضف ${step.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w8, DripColors.stone900, 1.25)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, ok ? w7 : FontWeight.w500, ok ? DripColors.brand : DripColors.stone500, 1.3)),
                if (p != null) Text(app.money(p.unitPrice(sel?.weight ?? '')), style: ts(11.5, w9, DripColors.brand, 1.3)),
              ]),
            ),
            if (p != null) Chip2('تغيير', bg: DripColors.brandSoft, fg: DripColors.brand, size: 10),
          ]),
        ),
      ),
    );
  }

  Widget _num(Widget child, bool done) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: done ? DripColors.brand : DripColors.brandSoft, shape: BoxShape.circle),
        child: Center(child: child),
      );
}

/// صورة البكج: القطع على قواعد متل الفترينة
class KitStage extends StatelessWidget {
  final List<KitStep> steps;
  final bool ready;
  const KitStage({super.key, required this.steps, required this.ready});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return AspectRatio(
      aspectRatio: 5 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: LayoutBuilder(builder: (context, c) {
          final W = c.maxWidth, H = c.maxHeight;
          final layers = <MapEntry<int, Widget>>[];
          for (final s in steps) {
            final ped = _peds[s.role];
            if (ped != null) {
              layers.add(MapEntry(ped.z * 2, Positioned(left: W * ped.left / 100, bottom: 0, width: W * ped.width / 100, height: H * ped.h / 100, child: const _Pedestal())));
            }
            final slot = _slots[s.role]!;
            final p = app.kbSelProduct(s.role);
            final on = app.kbActive == s.role && p == null;
            layers.add(MapEntry(
              slot.z * 2 + 1,
              Positioned(
                left: W * slot.left / 100,
                bottom: H * slot.bottom / 100,
                width: W * slot.width / 100,
                height: H * slot.height / 100,
                child: GestureDetector(
                  onTap: () => openKitWheel(context, s.role),
                  child: p == null ? _Placeholder(role: s.role, label: s.label, on: on) : _StageItem(product: p, cut: app.kbCutoutUrl(p)),
                ),
              ),
            ));
          }
          layers.sort((a, b) => a.key.compareTo(b.key));
          return Stack(children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(center: Alignment(0, -0.4), radius: 1.1, colors: [Color(0xFFFFFAF8), Color(0xFFFFF4F2), Color(0xFFF6E4DE)], stops: [0, .52, 1]),
                ),
              ),
            ),
            Positioned(top: -H * .09, right: -W * .09, child: PatternDeco(size: W * .36, opacity: .07)),
            Positioned(bottom: -H * .11, left: -W * .11, child: Transform.rotate(angle: math.pi, child: PatternDeco(size: W * .36, opacity: .07))),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: H * .34,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x009A3815), Color(0x129A3815)])),
              ),
            ),
            ...layers.map((e) => e.value),
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                decoration: BoxDecoration(color: const Color(0x9E000000), borderRadius: BorderRadius.circular(99)),
                child: Text('جهّزها على ذوقك', style: ts(12, w7, Colors.white)),
              ),
            ),
            if (ready)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(99), boxShadow: const [BoxShadow(color: Color(0xB39A3815), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8)]),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const LIcon(Lu.sparkles, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text('البكج جاهز', style: ts(12, w8, Colors.white)),
                  ]),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}

class _Pedestal extends StatelessWidget {
  const _Pedestal();
  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFFD6BBA9), Color(0xFFF4E6DC), Color(0xFFECDACE), Color(0xFFCDAE9A)], stops: [0, .36, .6, 1]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: -8,
        height: 16,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.elliptical(200, 8)),
            gradient: const RadialGradient(center: Alignment(0, -0.3), radius: 1.6, colors: [Color(0xFFFFF8F3), Color(0xFFEEDFD4), Color(0xFFDFC7B7)], stops: [0, .7, 1]),
            boxShadow: const [BoxShadow(color: Color(0x1F783C1E), offset: Offset(0, 1))],
          ),
        ),
      ),
    ]);
  }
}

class _Placeholder extends StatelessWidget {
  final String role, label;
  final bool on;
  const _Placeholder({required this.role, required this.label, required this.on});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final d = math.min(c.maxWidth * .9, c.maxHeight * .8);
      return Align(
        alignment: const Alignment(0, 0.6),
        child: SizedBox(
          width: d,
          height: d,
          child: CustomPaint(
            painter: _DashedCircle(on),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                LIcon(kbIcon(role), size: 18, color: const Color(0xBF9A3815)),
                const SizedBox(height: 2),
                Text(label, textAlign: TextAlign.center, style: ts(10.5, w8, const Color(0xBF9A3815), 1.2)),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

class _DashedCircle extends CustomPainter {
  final bool on;
  _DashedCircle(this.on);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    canvas.drawCircle(center, r, Paint()..color = const Color(0x80FFFFFF));
    final p = Paint()
      ..color = on ? DripColors.brand : const Color(0x529A3815)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (on) {
      canvas.drawCircle(center, r - 1, p);
      return;
    }
    const dashes = 28;
    for (var i = 0; i < dashes; i++) {
      final a0 = 2 * math.pi * i / dashes;
      canvas.drawArc(Rect.fromCircle(center: center, radius: r - 1), a0, math.pi / dashes, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle old) => old.on != on;
}

class _StageItem extends StatelessWidget {
  final Product product;
  final String cut;
  const _StageItem({required this.product, required this.cut});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(product.id),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: Transform.scale(scale: .82 + .18 * v, child: child))),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: -4,
          height: 12,
          child: FractionallySizedBox(
            widthFactor: .72,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                gradient: const RadialGradient(colors: [Color(0x42461C0A), Color(0x00461C0A)]),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: cut.isNotEmpty
              ? NetImage(cut, alignment: Alignment.bottomCenter)
              : ShaderMask(
                  shaderCallback: (r) => const RadialGradient(radius: .5, colors: [Colors.black, Colors.black, Colors.transparent], stops: [0, .6, 1]).createShader(r),
                  blendMode: BlendMode.dstIn,
                  child: NetImage(product.image, fit: BoxFit.cover),
                ),
        ),
      ]),
    );
  }
}

// =====================================================================
// عجلة الاختيار — شاشة كاملة لكل قطعة
// =====================================================================
Future<void> openKitWheel(BuildContext context, String role) {
  final app = AppScope.read(context);
  if (app.kbProducts(role).isEmpty) return Future.value();
  app.kbActive = role;
  return Navigator.of(context).push(PageRouteBuilder(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, a, __) => FadeTransition(opacity: a, child: KitWheel(role: role)),
  ));
}

class KitWheel extends StatefulWidget {
  final String role;
  const KitWheel({super.key, required this.role});
  @override
  State<KitWheel> createState() => _KitWheelState();
}

class _KitWheelState extends State<KitWheel> {
  late List<Product> items;
  late PageController ctrl;
  int idx = 0;
  String optColor = '', optWeight = '';

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    items = app.kbProducts(widget.role)..sort((a, b) => (b.effectiveStock() > 0 ? 1 : 0) - (a.effectiveStock() > 0 ? 1 : 0));
    final sel = app.kbSel[widget.role];
    final at = sel == null ? -1 : items.indexWhere((p) => p.id == sel.id);
    idx = at >= 0 ? at : 0;
    ctrl = PageController(initialPage: idx, viewportFraction: .66);
    _setOpts(at >= 0 ? sel : null);
  }

  void _setOpts(KitSel? keep) {
    final p = items[idx];
    if (keep != null && keep.id == p.id) {
      optColor = keep.color;
      optWeight = keep.weight;
      return;
    }
    final c = p.colors.where((c) => p.effectiveStock(c.name) > 0).firstOrNull;
    optColor = c?.name ?? '';
    final w = p.options.where((o) => p.effectiveStock(optColor, o.label) > 0).firstOrNull;
    optWeight = w?.label ?? '';
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  String _blurb(AppState app, Product p) {
    final d = p.desc.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (d.isNotEmpty) return d.length > 240 ? '${d.substring(0, 237)}…' : d;
    final cat = app.categoryById(p.categoryId);
    final parts = <String>[];
    if (cat != null && cat.name.isNotEmpty) parts.add('من تشكيلة ${cat.name}');
    if (p.brand.isNotEmpty) parts.add(p.brand);
    final colors = p.colors.map((c) => c.name).toList();
    if (colors.isNotEmpty) parts.add(colors.length > 1 ? 'متوفر بـ ${colors.length} ألوان: ${colors.take(4).join('، ')}' : 'اللون: ${colors.first}');
    final ws = p.options.map((o) => o.label).toList();
    if (ws.isNotEmpty) parts.add('الخيارات: ${ws.take(4).join('، ')}');
    final st = p.effectiveStock();
    parts.add(st <= 0 ? 'نفدت الكمية حالياً' : (st <= 3 ? 'آخر $st قطع بالمخزون' : 'متوفر وجاهز للشحن'));
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final step = AppState.kbSteps.firstWhere((s) => s.role == widget.role);
    final steps = app.kbAvailableSteps;
    final stepNo = steps.indexWhere((s) => s.role == widget.role) + 1;
    final p = items[idx];
    final out = p.effectiveStock(optColor, optWeight) <= 0;
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final discTop = size.height * .60;

    Widget chip(String label, bool sel, bool disabled, VoidCallback onTap, {Color? dot}) => Opacity(
          opacity: disabled ? .35 : 1.0,
          child: GestureDetector(
            onTap: disabled ? null : onTap,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: sel ? Colors.white : const Color(0x0FFFFFFF),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: sel ? Colors.white : const Color(0x59FFFFFF), width: 1.5),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (dot != null) ...[
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: const Color(0x99FFFFFF)))),
                  const SizedBox(width: 6),
                ],
                Text(label, style: ts(12.5, w7, sel ? DripColors.brand : Colors.white).copyWith(decoration: disabled ? TextDecoration.lineThrough : null)),
              ]),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: const Color(0xFFFFF4F2),
      body: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -0.64), radius: 1.2, colors: [Color(0xFFFFFAF8), Color(0xFFFFF4F2), Color(0xFFF5E3DD)], stops: [0, .55, 1]),
            ),
          ),
        ),
        // النص الخلفي
        Positioned(
          top: mq.padding.top + 72,
          left: 0,
          right: 0,
          height: size.height * .52,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: Column(key: ValueKey(p.id), children: [
              Text('${step.label} · ${(idx + 1).toString().padLeft(2, '0')}', style: ts(12, w8, DripColors.brand)),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
                child: Text(_blurb(app, p), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: ts(13.5, w7, const Color(0xFF6B5D55), 1.8)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(p.name, textAlign: TextAlign.center, maxLines: 2, style: ts(math.min(80.0, size.width * .17), w9, const Color(0x149A3815), 1.0)),
              ),
              SizedBox(height: size.height * .06),
            ]),
          ),
        ),
        // القرص البني
        Positioned(left: 0, right: 0, top: discTop - 70, bottom: 0, child: const CustomPaint(painter: _DiscPainter())),
        // المنتجات
        Positioned(
          top: mq.padding.top + 120,
          left: 0,
          right: 0,
          height: discTop - mq.padding.top - 100,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: PageView.builder(
              controller: ctrl,
              itemCount: items.length,
              onPageChanged: (i) => setState(() {
                idx = i;
                _setOpts(app.kbSel[widget.role]);
              }),
              itemBuilder: (context, i) {
                final it = items[i];
                final cut = app.kbCutoutUrl(it);
                return AnimatedBuilder(
                  animation: ctrl,
                  builder: (context, child) {
                    double page = idx.toDouble();
                    if (ctrl.hasClients && ctrl.position.haveDimensions) page = ctrl.page ?? page;
                    final dist = (page - i).abs().clamp(0.0, 1.0);
                    return Transform.translate(
                      offset: Offset(0, 40 * dist),
                      child: Transform.scale(scale: 1 - .38 * dist, child: Opacity(opacity: 1 - .35 * dist, child: child)),
                    );
                  },
                  child: GestureDetector(
                    onTap: () => ctrl.animateToPage(i, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic),
                    child: Stack(children: [
                      Positioned.fill(
                        child: cut.isNotEmpty
                            ? NetImage(cut, alignment: Alignment.bottomCenter)
                            : ShaderMask(
                                shaderCallback: (r) =>
                                    const RadialGradient(radius: .55, colors: [Colors.black, Colors.black, Colors.transparent], stops: [0, .7, 1]).createShader(r),
                                blendMode: BlendMode.dstIn,
                                child: NetImage(it.image, fit: BoxFit.contain),
                              ),
                      ),
                      if (it.effectiveStock() <= 0)
                        Positioned(top: 18, right: 22, child: Chip2('نفدت', bg: DripColors.stone900, fg: Colors.white, size: 11)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
        // الشريط العلوي
        Positioned(
          top: mq.padding.top + 8,
          left: 16,
          right: 16,
          child: Row(children: [
            RoundIconButton(Lu.x,
                onTap: () => Navigator.pop(context), bg: Colors.white, size: 44, iconSize: 20, shadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الخطوة $stepNo من ${steps.length}', style: ts(11, w7, DripColors.stone500)),
                Text(step.pick, style: ts(19, w9)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 4)]),
              child: Text('${idx + 1} / ${items.length}', textDirection: TextDirection.ltr, style: ts(12, w8, DripColors.brand)),
            ),
          ]),
        ),
        // المعلومات على القرص
        Positioned(
          top: discTop,
          left: 0,
          right: 0,
          bottom: 0,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, math.max(18.0, mq.padding.bottom)),
            child: Column(children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(p.name,
                    key: ValueKey('n${p.id}'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: ts(math.min(34.0, math.max(24.0, size.width * .075)), w9, Colors.white, 1.2)
                        .copyWith(shadows: const [Shadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 2))])),
              ),
              const SizedBox(height: 4),
              Text(app.money(p.unitPrice(optWeight)), style: ts(18, w9, DripColors.peach)),
              if (p.colors.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                  for (final c in p.colors)
                    chip(c.name, optColor == c.name, p.effectiveStock(c.name, optWeight) <= 0, () => setState(() => optColor = c.name), dot: hexColor(c.hex)),
                ]),
              ],
              if (p.options.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                  for (final w in p.options) chip(w.label, optWeight == w.label, p.effectiveStock(optColor, w.label) <= 0, () => setState(() => optWeight = w.label)),
                ]),
              ],
              const Spacer(),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(children: [
                  _arrow(Lu.chevronLeft, idx > 0 ? () => ctrl.previousPage(duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic) : null),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Pill(out ? 'نفدت الكمية' : 'اختيار ${step.the}',
                          height: 50,
                          fontSize: 15,
                          bg: out ? const Color(0x40FFFFFF) : Colors.white,
                          fg: out ? const Color(0xBFFFFFFF) : DripColors.brand,
                          icon: out ? null : Lu.check,
                          iconAfter: true,
                          onTap: out
                              ? null
                              : () {
                                  app.kbChoose(widget.role, p.id, optColor, optWeight);
                                  Navigator.pop(context);
                                }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _arrow(Lu.chevronRight, idx < items.length - 1 ? () => ctrl.nextPage(duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic) : null),
                ]),
              ),
              const SizedBox(height: 10),
              Text('اسحب يمين ويسار لتشوف كل الخيارات', style: ts(11, w7, const Color(0x8CFFFFFF))),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _arrow(IconData i, VoidCallback? f) => Opacity(
        opacity: f == null ? .3 : 1.0,
        child: GestureDetector(
          onTap: f,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x0FFFFFFF), border: Border.all(color: const Color(0x66FFFFFF), width: 1.5)),
            child: Center(child: LIcon(i, size: 20, color: Colors.white)),
          ),
        ),
      );
}

/// القرص البني مع حافة جبلية مسننة من فوق
class _DiscPainter extends CustomPainter {
  const _DiscPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const top = 70.0;
    final path = Path()..moveTo(0, top + 40);
    // حافة مسننة متل الجبال
    final pts = <Offset>[
      Offset(w * .00, top + 42),
      Offset(w * .10, top + 2),
      Offset(w * .18, top + 6),
      Offset(w * .26, top - 44),
      Offset(w * .33, top - 40),
      Offset(w * .40, top - 18),
      Offset(w * .46, top - 42),
      Offset(w * .50, top - 70),
      Offset(w * .54, top - 42),
      Offset(w * .60, top - 18),
      Offset(w * .67, top - 40),
      Offset(w * .74, top - 44),
      Offset(w * .82, top + 6),
      Offset(w * .90, top + 2),
      Offset(w * 1.0, top + 42),
    ];
    for (final p in pts) {
      path.lineTo(p.dx, p.dy);
    }
    path
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawShadow(path, const Color(0x663D1709), 18, false);
    final paint = Paint()
      ..shader = RadialGradient(center: const Alignment(0, -0.2), radius: .9, colors: const [Color(0xFF8A3A1A), Color(0xFF6E2C12), Color(0xFF5A230E)])
          .createShader(Rect.fromLTWH(0, 0, w, size.height));
    canvas.drawPath(path, paint);
    final ring = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipPath(path);
    canvas.drawCircle(Offset(w / 2, top + w * 1.05), w * 1.0, ring);
    canvas.drawCircle(Offset(w / 2, top + w * 1.15), w * 1.0, ring);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
