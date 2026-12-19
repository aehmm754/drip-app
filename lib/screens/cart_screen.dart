import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'invoice.dart';
import 'map_picker.dart';

class CartScreen extends StatefulWidget {
  final bool startCheckout;
  final bool isTab;
  final VoidCallback? onShop;
  final VoidCallback? onOrders;
  const CartScreen({super.key, this.startCheckout = false, this.isTab = false, this.onShop, this.onOrders});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late String step = widget.startCheckout ? 'checkout' : 'cart';
  OrderResult? done;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (step == 'checkout' && app.cart.isEmpty && done == null) step = 'cart';
    final title = step == 'cart' ? 'سلة التسوق' : (step == 'checkout' ? 'إتمام الطلب' : 'تم الطلب');
    final canPop = Navigator.of(context).canPop() && !widget.isTab;
    return PopScope(
      canPop: step != 'checkout' || widget.startCheckout,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step == 'checkout') setState(() => step = 'cart');
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(children: [
          Container(
            padding: EdgeInsets.fromLTRB(12, MediaQuery.of(context).padding.top + 6, 12, 10),
            decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: DripColors.stone100))),
            child: Row(children: [
              if (step == 'checkout' && !widget.startCheckout)
                RoundIconButton(Lu.arrowRight, onTap: () => setState(() => step = 'cart'))
              else if (canPop)
                RoundIconButton(Lu.arrowRight, onTap: () => Navigator.pop(context))
              else
                const SizedBox(width: 8),
              const SizedBox(width: 4),
              const LIcon(Lu.shoppingCart, size: 20, color: DripColors.brand),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: ts(18, w9))),
            ]),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: step == 'cart'
                  ? _CartStep(key: const ValueKey('cart'), onCheckout: () => setState(() => step = 'checkout'), onShop: widget.onShop, isTab: widget.isTab)
                  : step == 'checkout'
                      ? CheckoutForm(
                          key: const ValueKey('checkout'),
                          onDone: (r) => setState(() {
                                done = r;
                                step = 'success';
                              }))
                      : _SuccessView(
                          key: const ValueKey('success'),
                          r: done!,
                          onTrack: () {
                            setState(() {
                              step = 'cart';
                              done = null;
                            });
                            if (widget.onOrders != null) {
                              widget.onOrders!();
                            } else {
                              Navigator.of(context).popUntil((r) => r.isFirst);
                              ShellNav.goOrders?.call();
                            }
                          },
                          onShop: () {
                            setState(() {
                              step = 'cart';
                              done = null;
                            });
                            if (widget.onShop != null) {
                              widget.onShop!();
                            } else {
                              Navigator.of(context).popUntil((r) => r.isFirst);
                              ShellNav.goHome?.call();
                            }
                          },
                        ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// روابط للتنقل بين التبويبات من أي مكان
class ShellNav {
  static VoidCallback? goHome;
  static VoidCallback? goOrders;
  static VoidCallback? goCart;
}

class _CartStep extends StatefulWidget {
  final VoidCallback onCheckout;
  final VoidCallback? onShop;
  final bool isTab;
  const _CartStep({super.key, required this.onCheckout, this.onShop, required this.isTab});
  @override
  State<_CartStep> createState() => _CartStepState();
}

class _CartStepState extends State<_CartStep> {
  late final coupon = TextEditingController(text: AppScope.read(context).appliedCoupon?.code ?? '');
  String fb = '';
  bool fbOk = true;
  bool applying = false;

  @override
  void dispose() {
    coupon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mq = MediaQuery.of(context);
    if (app.cart.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(24)),
              child: const Center(child: LIcon(Lu.shoppingBag, size: 34, color: DripColors.brand)),
            ),
            const SizedBox(height: 14),
            Text('سلة التسوق فارغة حالياً', style: ts(15, w8, DripColors.stone500)),
            const SizedBox(height: 16),
            Pill('تسوّق الآن', expand: false, icon: Lu.arrowLeft, iconAfter: true, onTap: () {
              if (widget.onShop != null) {
                widget.onShop!();
              } else {
                Navigator.of(context).maybePop();
              }
            }),
          ]),
        ),
      );
    }
    final t = app.totals;
    final local = app.isLocalSypMode;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          for (final item in app.cart) _CartRow(item: item),
        ]),
      ),
      Container(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + (widget.isTab ? 86 + mq.padding.bottom : mq.padding.bottom)),
        decoration: const BoxDecoration(color: Color(0xB3FAFAF9), border: Border(top: BorderSide(color: DripColors.stone100))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: coupon,
                textCapitalization: TextCapitalization.characters,
                style: ts(13, w7),
                decoration: fieldDeco('لديك كود خصم؟ أدخله هنا', dense: true),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 84,
              child: Pill('تطبيق', height: 42, fontSize: 12, bg: DripColors.stone900, loading: applying, onTap: () async {
                setState(() => applying = true);
                final (ok, msg) = await app.applyCoupon(coupon.text);
                if (!mounted) return;
                setState(() {
                  applying = false;
                  fb = msg;
                  fbOk = ok;
                });
              }),
            ),
          ]),
          if (fb.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(fb, style: ts(12, w7, fbOk ? DripColors.emerald700 : DripColors.red600))),
          const SizedBox(height: 10),
          _row('المجموع الفرعي', app.money(t.subtotal)),
          if (t.discount > 0) _row('الخصم', '-${app.money(t.discount)}', color: DripColors.emerald700, bold: true),
          _row('التوصيل', app.shippingLabel),
          if (t.codFee > 0) _row('رسوم الدفع عند الاستلام', fmtUSDText(t.codFee)),
          const Divider(height: 18, color: DripColors.stone200),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('الإجمالي النهائي', style: ts(16, w9))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(app.money(t.total), style: ts(16, w9, DripColors.brand)),
              if (!local && app.fmtSYP(t.total).isNotEmpty) Text(app.fmtSYP(t.total), style: ts(12, w7, DripColors.stone500)),
            ]),
          ]),
          const SizedBox(height: 12),
          Pill('متابعة إتمام الطلب', height: 52, onTap: widget.onCheckout, shadow: const [BoxShadow(color: Color(0x449A3815), blurRadius: 14, offset: Offset(0, 6))]),
        ]),
      ),
    ]);
  }

  Widget _row(String a, String b, {Color color = DripColors.stone600, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: ts(14, bold ? w7 : FontWeight.w500, color))),
          Text(b, style: ts(14, w7, color)),
        ]),
      );
}

class _CartRow extends StatelessWidget {
  final CartItem item;
  const _CartRow({required this.item});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final local = app.isLocalSypMode;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: DripColors.stone200)),
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(12)),
          child: NetImage(item.image),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, w7, DripColors.stone900, 1.4)),
            if (item.color.isNotEmpty || item.weightLabel.isNotEmpty || item.bundle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 4, runSpacing: 4, children: [
                  if (item.color.isNotEmpty) Chip2('اللون: ${item.color}'),
                  if (item.weightLabel.isNotEmpty) Chip2('الوزن: ${item.weightLabel}', bg: DripColors.brandSoft, fg: DripColors.brand),
                  if (item.bundle.isNotEmpty) Chip2('ضمن البكج −${app.kbPercentLabel}%', bg: DripColors.emerald50, fg: DripColors.emerald700),
                ]),
              ),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(text: local ? app.fmtSYP(item.price) : fmtUSDText(item.price), style: ts(14, w9, DripColors.brand)),
              if (!local && app.fmtSYP(item.price).isNotEmpty) TextSpan(text: '  ${app.fmtSYP(item.price)}', style: ts(11, w7, DripColors.stone500)),
            ])),
          ]),
        ),
        const SizedBox(width: 6),
        item.bundle.isNotEmpty
            ? Pill('إزالة البكج', expand: false, height: 30, fontSize: 10.5, bg: DripColors.stone100, fg: DripColors.stone600, onTap: () => app.removeBundle(item.bundle))
            : QtyStepper(qty: item.qty, onPlus: () => app.updateQty(item.cartKey, 1), onMinus: () => app.updateQty(item.cartKey, -1)),
      ]),
    );
  }
}

// =====================================================================
// نموذج إتمام الطلب
// =====================================================================
class CheckoutForm extends StatefulWidget {
  final void Function(OrderResult) onDone;
  const CheckoutForm({super.key, required this.onDone});
  @override
  State<CheckoutForm> createState() => _CheckoutFormState();
}

class _CheckoutFormState extends State<CheckoutForm> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final govAddress = TextEditingController();
  final notes = TextEditingController();
  final coupon = TextEditingController();
  String city = 'دمشق';
  String couponFb = '';
  bool couponOk = true;
  bool applying = false;
  bool submitting = false;
  Uint8List? receiptBytes;
  String receiptDataUrl = '';

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    final c = app.customer;
    if (c != null) {
      name.text = c.name;
      phone.text = c.phone;
    }
    coupon.text = app.appliedCoupon?.code ?? '';
    if (app.ship.mode == 'governorates' && app.ship.cities.isEmpty) app.loadBabelCities();
  }

  @override
  void dispose() {
    for (final c in [name, phone, address, govAddress, notes, coupon]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    try {
      final picker = ImagePicker();
      XFile? f = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1100, imageQuality: 78);
      if (f == null) return;
      var bytes = await f.readAsBytes();
      if (bytes.length > 950 * 1024) {
        f = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 60);
        if (f == null) return;
        bytes = await f.readAsBytes();
      }
      String? mime;
      if (bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
        mime = 'image/jpeg';
      } else if (bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50) {
        mime = 'image/png';
      } else if (bytes.length > 12 && bytes[0] == 0x52 && bytes[8] == 0x57) {
        mime = 'image/webp';
      }
      if (mime == null) {
        showToast('يرجى اختيار صورة بصيغة JPG أو PNG أو WebP فقط');
        return;
      }
      if (bytes.length > 1400 * 1024) {
        showToast('حجم الصورة كبير جداً، جرّب لقطة شاشة للوصل');
        return;
      }
      setState(() {
        receiptBytes = bytes;
        receiptDataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
      });
    } catch (_) {
      showToast('تعذّر فتح الصور، اسمح للتطبيق بالوصول للصور من الإعدادات');
    }
  }

  Future<void> _openMap() async {
    final app = AppScope.read(context);
    final r = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => MapPickerScreen(lat: app.ship.lat, lng: app.ship.lng)));
    if (r != null) {
      app.setLocation(r.latitude, r.longitude);
      if (app.ship.mode == 'governorates') {
        // بالمحافظات الموقع اختياري
      }
    }
  }

  Future<void> _gps() async {
    final app = AppScope.read(context);
    showToast('جارٍ تحديد موقعك بدقة...');
    final pos = await getGpsPosition();
    if (pos == null) return;
    app.setLocation(pos.latitude, pos.longitude);
    if (app.ship.mode == 'governorates') {
      await app.resolveBabelByCoords(pos.latitude, pos.longitude);
    } else {
      showToast('تم تحديد موقعك بدقة على الخريطة');
    }
  }

  Future<void> _submit() async {
    final app = AppScope.read(context);
    FocusScope.of(context).unfocus();
    setState(() => submitting = true);
    final r = await app.submitOrder(
      name: name.text,
      phone: phone.text,
      localCity: city,
      localAddress: address.text,
      govAddress: govAddress.text,
      notes: notes.text,
      receiptDataUrl: receiptDataUrl,
    );
    if (!mounted) return;
    setState(() => submitting = false);
    if (r.ok) {
      widget.onDone(r);
    } else {
      showToast(r.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.ship;
    final isGov = s.mode == 'governorates';
    final t = app.totals;
    final local = app.isLocalSypMode;
    final syp = app.fmtSYP(t.total);
    final btn = local ? 'تأكيد الطلب — $syp' : (syp.isNotEmpty ? 'تأكيد الطلب — ${fmtUSDText(t.total)} ($syp)' : 'تأكيد الطلب — ${fmtUSDText(t.total)}');
    final mq = MediaQuery.of(context);

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const FieldLabel('الاسم الكامل *'),
          TextField(controller: name, maxLength: 80, style: ts(14, w7), decoration: fieldDeco('مثال: أحمد العلي').copyWith(counterText: '')),
          const SizedBox(height: 12),
          const FieldLabel('رقم الهاتف / واتساب *'),
          TextField(
            controller: phone,
            maxLength: 20,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: ts(14, w7),
            decoration: fieldDeco('09xxxxxxxx').copyWith(counterText: ''),
          ),
          const SizedBox(height: 14),
          const FieldLabel('نوع التوصيل *'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: ChoiceCard(
                selected: !isGov,
                onTap: () => app.setDeliveryMode('local'),
                icon: Lu.bike,
                title: 'توصيل لدمشق وريفها',
                sub: app.wadilyEnabled ? 'عبر وديلي · فوري أو توفيري' : 'حسب موقعك على الخريطة',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoiceCard(selected: isGov, onTap: () => app.setDeliveryMode('governorates'), icon: Lu.truck, title: 'شحن للمحافظات', sub: 'عبر Babel Express'),
            ),
          ]),
          const SizedBox(height: 14),
          if (!isGov) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const FieldLabel('المنطقة *'),
                  PickerField(
                    value: city,
                    placeholder: 'المنطقة',
                    options: const [PickerOption('دمشق', 'دمشق'), PickerOption('ريف دمشق', 'ريف دمشق')],
                    onChanged: (v) => setState(() => city = v),
                    title: 'اختر المنطقة',
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const FieldLabel('العنوان التفصيلي *'),
                  TextField(controller: address, maxLength: 160, style: ts(14, w7), decoration: fieldDeco('الحي، الشارع، البناء').copyWith(counterText: '')),
                ]),
              ),
            ]),
            if (app.wadilyEnabled) ...[const SizedBox(height: 12), _WadilyBox(onRetry: app.fetchWadilyQuote)],
          ] else
            _BabelBox(govAddress: govAddress, onGps: _gps),
          const SizedBox(height: 12),
          // الموقع
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xCCFAFAF9), borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const LIcon(Lu.mapPin, size: 16, color: DripColors.brand),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    const TextSpan(text: 'تحديد الموقع بدقة للتوصيل '),
                    if (!isGov) TextSpan(text: '*', style: ts(12, w8, DripColors.red600)),
                  ]), style: ts(12, w8, DripColors.stone800)),
                ),
                Pill('موقعي الحالي (GPS)', expand: false, height: 30, fontSize: 11, icon: Lu.crosshair, onTap: _gps),
              ]),
              const SizedBox(height: 10),
              MapPreview(lat: s.lat, lng: s.lng, onTap: _openMap),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Text(
                    s.lat != null ? 'تم تحديد الموقع بدقة (${s.lat}, ${s.lng})' : 'اضغط على الخريطة أو زر GPS لتحديد موقعك بدقة',
                    style: ts(11, s.lat != null ? w8 : w7, s.lat != null ? DripColors.emerald700 : DripColors.stone500),
                  ),
                ),
                if (s.lat != null) GestureDetector(onTap: app.clearLocation, child: Text('مسح', style: ts(11, w7, DripColors.red600))),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          const Divider(color: DripColors.stone100, height: 1),
          const SizedBox(height: 12),
          FieldLabel(local ? 'طريقة الدفع (بالليرة السورية)' : 'طريقة الدفع (بالدولار الأمريكي \$)'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: ChoiceCard(
                selected: app.payment == 'cod',
                onTap: () => app.setPayment('cod'),
                icon: Lu.banknote,
                title: 'عند الاستلام',
                titleSize: 14,
                sub: isGov && app.codFeeUsd > 0 ? 'ادفع نقداً للمندوب (+${fmtUSDText(app.codFeeUsd)} رسوم)' : 'ادفع نقداً للمندوب',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoiceCard(selected: app.payment == 'shamcash', onTap: () => app.setPayment('shamcash'), icon: Lu.qrCode, title: 'شام كاش', titleSize: 14, sub: 'تحويل + إرفاق وصل'),
            ),
          ]),
          if (t.codFee > 0) ...[
            const SizedBox(height: 10),
            InfoBox('شركة الشحن تفرض ${fmtUSDText(t.codFee)} على الطلبات المدفوعة عند الاستلام، وأضفناها لإجمالي طلبك. اختر «شام كاش» لتجنّبها.', icon: Lu.info),
          ],
          if (app.payment == 'shamcash') ...[
            const SizedBox(height: 12),
            _ShamBox(amount: local ? 'المبلغ: $syp' : (syp.isNotEmpty ? '${fmtUSDText(t.total)} • $syp' : 'المبلغ: ${fmtUSDText(t.total)}'), receipt: receiptBytes, onPick: _pickReceipt),
          ],
          const SizedBox(height: 14),
          const Divider(color: DripColors.stone100, height: 1),
          const SizedBox(height: 12),
          const FieldLabel('كود الخصم (اختياري)'),
          Row(children: [
            Expanded(child: TextField(controller: coupon, textCapitalization: TextCapitalization.characters, style: ts(13, w7), decoration: fieldDeco('أدخل كود الخصم هنا', dense: true))),
            const SizedBox(width: 8),
            SizedBox(
              width: 84,
              child: Pill('تطبيق', height: 42, fontSize: 12, bg: DripColors.stone900, loading: applying, onTap: () async {
                setState(() => applying = true);
                final (ok, msg) = await app.applyCoupon(coupon.text);
                if (!mounted) return;
                setState(() {
                  applying = false;
                  couponFb = msg;
                  couponOk = ok;
                });
              }),
            ),
          ]),
          if (couponFb.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(couponFb, style: ts(12, w7, couponOk ? DripColors.emerald700 : DripColors.red600))),
          const SizedBox(height: 12),
          const FieldLabel('ملاحظات إضافية (اختياري)'),
          TextField(controller: notes, maxLength: 200, style: ts(14, w7), decoration: fieldDeco('مثال: نوع الطحنة المطلوبة أو وقت التوصيل').copyWith(counterText: '')),
          const SizedBox(height: 14),
          // ملخص
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
            child: Column(children: [
              _sum('المجموع الفرعي', app.money(t.subtotal)),
              if (t.discount > 0) _sum('الخصم', '-${app.money(t.discount)}', c: DripColors.emerald700),
              _sum('التوصيل', app.shippingLabel),
              if (t.codFee > 0) _sum('رسوم الدفع عند الاستلام', fmtUSDText(t.codFee)),
              const Divider(height: 16, color: DripColors.stone200),
              Row(children: [
                Expanded(child: Text('الإجمالي', style: ts(15, w9))),
                Text(app.money(t.total), style: ts(15, w9, DripColors.brand)),
              ]),
            ]),
          ),
        ]),
      ),
      Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + mq.padding.bottom),
        decoration: const BoxDecoration(color: DripColors.stone50, border: Border(top: BorderSide(color: DripColors.stone100))),
        child: Pill(btn, height: 54, fontSize: 14, icon: Lu.circleCheck, loading: submitting, onTap: _submit, shadow: const [BoxShadow(color: Color(0x449A3815), blurRadius: 14, offset: Offset(0, 6))]),
      ),
    ]);
  }

  Widget _sum(String a, String b, {Color c = DripColors.stone600}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(a, style: ts(13, FontWeight.w500, c))), Text(b, style: ts(13, w7, c))]),
      );
}

class _WadilyBox extends StatelessWidget {
  final Future<void> Function() onRetry;
  const _WadilyBox({required this.onRetry});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.ship;
    Widget status;
    if (s.lat == null) {
      status = Text('حدّد موقعك على الخريطة بالأسفل أو اضغط «موقعي الحالي» لعرض أسعار التوصيل', style: ts(11, w7, DripColors.stone500, 1.5));
    } else if (s.wLoading) {
      status = Text('جارِ حساب سعر التوصيل…', style: ts(11, w7, DripColors.stone500));
    } else if (s.wError.isNotEmpty) {
      status = Row(children: [
        Expanded(child: Text(s.wError, style: ts(11, w7, DripColors.red600))),
        GestureDetector(onTap: onRetry, child: Text('إعادة المحاولة', style: ts(11, w9, DripColors.red600).copyWith(decoration: TextDecoration.underline))),
      ]);
    } else {
      status = Text(s.wServices.isNotEmpty ? 'اختر سرعة التوصيل:' : '', style: ts(11, w7, DripColors.stone600));
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0x66FFF7ED), borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.orange200)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const LIcon(Lu.bike, size: 16, color: DripColors.brand),
          const SizedBox(width: 6),
          Expanded(child: Text('التوصيل داخل دمشق وريفها عبر وديلي', style: ts(12, w9, DripColors.brand))),
        ]),
        const SizedBox(height: 8),
        status,
        if (s.lat != null && !s.wLoading && s.wError.isEmpty)
          for (final w in s.wServices) ...[
            const SizedBox(height: 8),
            Builder(builder: (_) {
              final id = strOf(w['serviceId']);
              final on = id == s.wSelectedId;
              final usd = app.wadilyUsd(w);
              final eco = w['kind'] == 'economy';
              final price = usd > 0 && app.fmtSYP(usd).isNotEmpty ? app.fmtSYP(usd) : app.fmtSypLabel(numOf(w['fee']), 'SYP', s.wIsNewSYP);
              return Material(
                color: on ? DripColors.brandSoft : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? DripColors.brand : DripColors.stone200, width: 2)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => app.selectWadily(id),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: on ? DripColors.brand : DripColors.stone100, borderRadius: BorderRadius.circular(12)),
                        child: Center(child: LIcon(eco ? Lu.piggyBank : Lu.zap, size: 17, color: on ? Colors.white : DripColors.stone600)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(strOf(w['label'], strOf(w['name'])), style: ts(13, w8)),
                          Text('دراجة نارية · وديلي${eco ? ' · الأوفر' : ''}', style: ts(11, w7, DripColors.stone500)),
                        ]),
                      ),
                      Text(price, style: ts(13.5, w9, DripColors.brand)),
                    ]),
                  ),
                ),
              );
            }),
          ],
      ]),
    );
  }
}

class _BabelBox extends StatelessWidget {
  final TextEditingController govAddress;
  final Future<void> Function() onGps;
  const _BabelBox({required this.govAddress, required this.onGps});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.ship;
    String priceText;
    if (s.loading) {
      priceText = 'جارٍ حساب أجرة الشحن...';
    } else if (!s.calculated) {
      priceText = s.hasService ? 'اختر الحي لحساب الأجرة' : 'الخدمة غير متوفرة';
    } else {
      priceText = app.fmtSypLabel(s.price, s.currency, s.isNewSYP);
    }
    List<PickerOption> opts(List<Map<String, dynamic>> l, {bool nb = false}) => l
        .map((e) => PickerOption(strOf(e['id']), strOf(e['name']) + (nb && e['hasService'] == false ? ' (خارج التغطية)' : '')))
        .toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0x66FFF7ED), borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.orange200)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const LIcon(Lu.truck, size: 16, color: DripColors.brand),
          const SizedBox(width: 6),
          Expanded(child: Text('تفاصيل الشحن عبر Babel Express', style: ts(12, w9, DripColors.brand))),
        ]),
        const SizedBox(height: 8),
        Pill('تحديد الحي تلقائياً عبر GPS', height: 34, fontSize: 11.5, icon: Lu.navigation, onTap: onGps),
        const SizedBox(height: 12),
        Text('طريقة استلام الشحنة *', style: ts(11, w7, DripColors.stone600)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: ChoiceCard(
                selected: s.deliveryType != 'branch',
                onTap: () => app.setBabelDeliveryType('address'),
                title: 'توصيل إلى باب المنزل (مندوب)',
                titleSize: 12,
                radius: 12,
                padding: const EdgeInsets.all(10)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ChoiceCard(
                selected: s.deliveryType == 'branch',
                onTap: () => app.setBabelDeliveryType('branch'),
                title: 'استلام من فرع بابل إكسبريس',
                titleSize: 12,
                radius: 12,
                padding: const EdgeInsets.all(10)),
          ),
        ]),
        if (s.gpsDetected.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: DripColors.emerald50, borderRadius: BorderRadius.circular(12), border: Border.all(color: DripColors.emerald200)),
            child: Row(children: [
              Expanded(child: Text(s.gpsDetected, style: ts(12, w7, DripColors.emerald800))),
              GestureDetector(onTap: app.clearBabelGps, child: Text('تغيير', style: ts(11, w7, DripColors.stone600).copyWith(decoration: TextDecoration.underline))),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Text('المحافظة *', style: ts(11, w7, DripColors.stone600)),
        const SizedBox(height: 4),
        PickerField(
          value: s.cityId?.toString() ?? '',
          placeholder: s.citiesLoading ? 'جارٍ تحميل المحافظات...' : 'اختر المحافظة',
          options: opts(s.cities),
          title: 'اختر المحافظة',
          onChanged: (v) => app.onBabelCity(int.tryParse(v)),
          onOpenEmpty: s.cities.isEmpty && !s.citiesLoading ? app.loadBabelCities : null,
        ),
        const SizedBox(height: 8),
        Text('المنطقة *', style: ts(11, w7, DripColors.stone600)),
        const SizedBox(height: 4),
        PickerField(
          value: s.areaId?.toString() ?? '',
          placeholder: s.areasLoading ? 'جارٍ التحميل...' : 'اختر المنطقة',
          options: opts(s.areas),
          enabled: s.cityId != null && !s.areasLoading,
          title: 'اختر المنطقة',
          onChanged: (v) => app.onBabelArea(int.tryParse(v)),
        ),
        const SizedBox(height: 8),
        Text('الحي *', style: ts(11, w7, DripColors.stone600)),
        const SizedBox(height: 4),
        PickerField(
          value: s.neighbourhoodId?.toString() ?? '',
          placeholder: s.nbLoading ? 'جارٍ التحميل...' : 'اختر الحي',
          options: opts(s.neighbourhoods, nb: true),
          enabled: s.areaId != null && !s.nbLoading,
          title: 'اختر الحي',
          onChanged: (v) => app.onBabelNeighbourhood(int.tryParse(v)),
          fallbackLabel: s.neighbourhoodName,
        ),
        const SizedBox(height: 10),
        Text(s.deliveryType == 'branch' ? 'العنوان التفصيلي للشحن (اختياري للاستلام من الفرع)' : 'العنوان التفصيلي للشحن *', style: ts(11, w7, DripColors.stone600)),
        const SizedBox(height: 4),
        TextField(
          controller: govAddress,
          maxLength: 160,
          style: ts(13, w7),
          decoration: fieldDeco(s.deliveryType == 'branch' ? 'اختياري — سيتم اعتماد الاستلام من الفرع' : 'الشارع، البناء، أقرب علامة مميزة', dense: true).copyWith(counterText: ''),
        ),
        if (s.alert.isNotEmpty) ...[
          const SizedBox(height: 10),
          InfoBox(s.alert, bg: DripColors.red50, border: DripColors.red200, fg: DripColors.red700),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: DripColors.stone200)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('أجرة الشحن (Babel Express)', style: ts(12, w7, DripColors.stone700)),
                Text('الوزن التقديري للسلة: ${app.cartWeightKg} كغ', style: ts(11, w6, DripColors.stone400)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(priceText, style: ts(12.5, w9, DripColors.brand)),
              if (s.calculated && s.usdEquivalent > 0) Text('يعادل ${fmtUSDText(s.usdEquivalent)}', style: ts(11, w7, DripColors.stone500)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _ShamBox extends StatelessWidget {
  final String amount;
  final Uint8List? receipt;
  final VoidCallback onPick;
  const _ShamBox({required this.amount, required this.receipt, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final qr = app.shamQr;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.orange200)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('امسح باركود شام كاش للتحويل', style: ts(12, w9, DripColors.brand))),
          Chip2(amount, bg: Colors.white, fg: DripColors.brand, size: 11.5, border: const BorderSide(color: DripColors.orange200)),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 208,
                child: qr.startsWith('data:image/') || qr.startsWith('https://')
                    ? NetImage(qr, fallbackAsset: 'assets/images/sham-qr.webp')
                    : Image.asset('assets/images/sham-qr.webp'),
              ),
            ),
            const SizedBox(height: 10),
            Text(app.shamAccount, style: ts(14, w9, DripColors.brand)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(12), border: Border.all(color: DripColors.stone200)),
              child: Row(children: [
                Expanded(child: Text(app.shamCode, textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Courier', fontSize: 11, color: DripColors.stone700))),
                Pill('نسخ الكود', expand: false, height: 28, fontSize: 11, onTap: () {
                  Clipboard.setData(ClipboardData(text: app.shamCode));
                  showToast('تم نسخ كود شام كاش بنجاح');
                }),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('إرفاق صورة وصل التحويل *', style: ts(12, w7, DripColors.stone800)),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onPick,
          child: CustomPaint(
            painter: _DashedRect(),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: receipt != null
                  ? Column(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(receipt!, height: 140, fit: BoxFit.contain)),
                      const SizedBox(height: 6),
                      Text('اضغط لتغيير الصورة', style: ts(11, w7, DripColors.stone500)),
                    ])
                  : Column(children: [
                      const LIcon(Lu.cloudUpload, size: 26, color: DripColors.brand),
                      const SizedBox(height: 4),
                      Text('اضغط هنا لاختيار صورة الوصل', style: ts(12, w7, DripColors.stone600)),
                    ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _DashedRect extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFFDBA74)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(rr);
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =====================================================================
// قائمة اختيار مع بحث (متل قوائم الموقع المحسّنة)
// =====================================================================
class PickerOption {
  final String value, label;
  const PickerOption(this.value, this.label);
}

class PickerField extends StatelessWidget {
  final String value;
  final String placeholder;
  final List<PickerOption> options;
  final void Function(String) onChanged;
  final bool enabled;
  final String title;
  final VoidCallback? onOpenEmpty;
  final String fallbackLabel;
  const PickerField(
      {super.key,
      required this.value,
      required this.placeholder,
      required this.options,
      required this.onChanged,
      this.enabled = true,
      required this.title,
      this.onOpenEmpty,
      this.fallbackLabel = ''});

  @override
  Widget build(BuildContext context) {
    final cur = options.where((o) => o.value == value).firstOrNull;
    final label = cur?.label ?? (value.isNotEmpty && fallbackLabel.isNotEmpty ? fallbackLabel : '');
    return Opacity(
      opacity: enabled ? 1.0 : .6,
      child: Material(
        color: enabled ? Colors.white : DripColors.stone100,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE7DDD6), width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: !enabled
              ? null
              : () async {
                  if (options.isEmpty) {
                    onOpenEmpty?.call();
                    return;
                  }
                  final v = await showDripSheet<String>(context, _PickerSheet(title: title, options: options, value: value));
                  if (v != null) onChanged(v);
                },
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Expanded(
                child: Text(label.isEmpty ? placeholder : label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, label.isEmpty ? w6 : w7, label.isEmpty ? DripColors.stone400 : DripColors.stone900)),
              ),
              const LIcon(Lu.chevronDown, size: 16, color: DripColors.stone500),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PickerSheet extends StatefulWidget {
  final String title, value;
  final List<PickerOption> options;
  const _PickerSheet({required this.title, required this.options, required this.value});
  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    String norm(String s) => s
        .toLowerCase()
        .replaceAll(RegExp('[إأآا]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .trim();
    final list = q.isEmpty ? widget.options : widget.options.where((o) => norm(o.label).contains(norm(q))).toList();
    return SheetFrame(
      title: widget.title,
      maxHeightFactor: .8,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.options.length > 8) ...[
          TextField(
            onChanged: (v) => setState(() => q = v),
            style: ts(14, w7),
            decoration: fieldDeco('ابحث…', prefix: const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: LIcon(Lu.search, size: 16, color: DripColors.stone400)))
                .copyWith(prefixIconConstraints: const BoxConstraints(minWidth: 40)),
          ),
          const SizedBox(height: 10),
        ],
        if (list.isEmpty) const EmptyNote('ما في نتائج'),
        for (final o in list)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(context, o.value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              decoration: BoxDecoration(color: o.value == widget.value ? DripColors.brandSoft : null, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(child: Text(o.label, style: ts(14, o.value == widget.value ? w8 : w7, o.value == widget.value ? DripColors.brand : DripColors.stone800))),
                if (o.value == widget.value) const LIcon(Lu.check, size: 16, color: DripColors.brand),
              ]),
            ),
          ),
      ]),
    );
  }
}

// =====================================================================
// بعد نجاح الطلب
// =====================================================================
class _SuccessView extends StatelessWidget {
  final OrderResult r;
  final VoidCallback onTrack, onShop;
  const _SuccessView({super.key, required this.r, required this.onTrack, required this.onShop});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final syp = app.fmtSYP(r.total);
    final totalTxt = (!r.isGov && syp.isNotEmpty) ? syp : (syp.isNotEmpty ? '${fmtUSDText(r.total)} ($syp)' : fmtUSDText(r.total));
    final wa = Uri.encodeComponent(
        'مرحباً متجر Drip، قمت بتأكيد طلب جديد:\nرقم الطلب: ${r.orderId}\nالاسم: ${r.invoice['customer_name']}\nالمحافظة: ${r.invoice['city']}\nالإجمالي: ${fmtUSDText(r.total)}\nالدفع: ${r.payMethod == 'shamcash' ? 'شام كاش' : 'عند الاستلام'}');
    return ListView(padding: EdgeInsets.fromLTRB(24, 30, 24, 30 + MediaQuery.of(context).padding.bottom + 70), children: [
      Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(color: DripColors.emerald100, shape: BoxShape.circle),
          child: const Center(child: LIcon(Lu.check, size: 36, color: DripColors.emerald700)),
        ),
      ),
      const SizedBox(height: 16),
      Text('تم استلام طلبك بنجاح', textAlign: TextAlign.center, style: ts(20, w9)),
      const SizedBox(height: 6),
      Text('تم إرسال بيانات الطلب بشكل آمن ومباشر إلى إدارة متجر Drip.', textAlign: TextAlign.center, style: ts(13.5, FontWeight.w500, DripColors.stone600)),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
        child: Column(children: [
          _kv('رقم الطلب:', r.orderId, DripColors.brand),
          _kv('الإجمالي:', totalTxt, DripColors.stone900),
          _kv('طريقة الدفع:', r.payMethod == 'shamcash' ? 'شام كاش (تم إرفاق الوصل)' : 'الدفع عند الاستلام', DripColors.stone900),
        ]),
      ),
      const SizedBox(height: 16),
      Pill('عرض الفاتورة', bg: DripColors.stone900, icon: Lu.receiptText, onTap: () => openInvoice(context, r.invoice)),
      const SizedBox(height: 10),
      Pill('تابع طلبك خطوة بخطوة', icon: Lu.packageSearch, onTap: onTrack),
      const SizedBox(height: 10),
      Pill('متابعة الطلب عبر واتساب', bg: DripColors.whatsapp, onTap: () => openUrl('https://wa.me/${app.whatsapp}?text=$wa')),
      const SizedBox(height: 10),
      Pill('العودة للتسوق', bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone300), onTap: onShop),
    ]);
  }

  Widget _kv(String k, String v, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(k, style: ts(14, FontWeight.w500, DripColors.stone500)),
          const SizedBox(width: 8),
          Expanded(child: Text(v, textAlign: TextAlign.left, style: ts(14, w9, c))),
        ]),
      );
}
