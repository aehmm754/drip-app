import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'config.dart';
import 'format.dart';
import 'kit_cutouts.dart';
import 'models.dart';

final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
OverlayEntry? _toastEntry;
Timer? _toastTimer;

/// رسالة صغيرة فوق كل شي (حتى فوق النوافذ المنبثقة)
void showToast(String msg) {
  if (msg.isEmpty) return;
  final overlay = navKey.currentState?.overlay;
  if (overlay == null) return;
  _toastTimer?.cancel();
  _toastEntry?.remove();
  final entry = OverlayEntry(
    builder: (ctx) {
      final mq = MediaQuery.of(ctx);
      return Positioned(
        left: 20,
        right: 20,
        bottom: mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom + 16 : mq.padding.bottom + 96,
        child: IgnorePointer(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child)),
                child: Material(
                  color: DripColors.stone900,
                  borderRadius: BorderRadius.circular(18),
                  elevation: 8,
                  shadowColor: const Color(0x66000000),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white, height: 1.5)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2700), () {
    if (_toastEntry == entry) {
      entry.remove();
      _toastEntry = null;
    }
  });
}

class KitStep {
  final String role, label, pick, the;
  final IconData? icon;
  const KitStep(this.role, this.label, this.pick, this.the, [this.icon]);
}

class KitSel {
  String id, color, weight;
  KitSel(this.id, this.color, this.weight);
}

class AddResult {
  final bool ok;
  final bool needsChoice;
  final String message;
  final String title;
  final double price;
  final String image;
  const AddResult({this.ok = false, this.needsChoice = false, this.message = '', this.title = '', this.price = 0, this.image = ''});
}

class OrderResult {
  final bool ok;
  final String error;
  final String orderId;
  final double total;
  final bool isGov;
  final String payMethod;
  final Map<String, dynamic> invoice;
  const OrderResult({this.ok = false, this.error = '', this.orderId = '', this.total = 0, this.isGov = false, this.payMethod = 'cod', this.invoice = const {}});
}

// =====================================================================
// حالة الشحن (نفس babelShippingState + wadilyState بالموقع)
// =====================================================================
class ShipState {
  String mode = 'local'; // local | governorates
  String deliveryType = 'address'; // address | branch
  List<Map<String, dynamic>> cities = [], areas = [], neighbourhoods = [];
  int? cityId, areaId, neighbourhoodId;
  String cityName = '', areaName = '', neighbourhoodName = '';
  bool hasService = true;
  double price = 0, basePrice = 0, surcharge = 0, usdEquivalent = 0;
  String currency = 'SYP';
  bool isNewSYP = false;
  String quoteId = '';
  bool calculated = false, loading = false;
  String alert = '';
  bool citiesLoading = false, areasLoading = false, nbLoading = false;
  String gpsDetected = '';

  // وديلي
  String wQuoteId = '';
  List<Map<String, dynamic>> wServices = [];
  String wSelectedId = '';
  bool wIsNewSYP = true, wLoading = false;
  String wError = '';
  int wSeq = 0;

  // الموقع على الخريطة
  double? lat, lng;

  void resetBabelPrice() {
    calculated = false;
    price = 0;
    basePrice = 0;
    surcharge = 0;
    usdEquivalent = 0;
    quoteId = '';
  }
}

class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;
  bool ready = false;
  bool syncing = false;

  Map<String, dynamic> settings = {};
  Map<String, dynamic> theme = {};
  Map<String, dynamic> hero = {};
  Map<String, dynamic> promo = {};
  Map<String, dynamic> kit = {};
  Map<String, dynamic> paymentBanner = {};
  List<Category> categories = [];
  List<Product> products = [];

  List<CartItem> cart = [];
  List<String> favorites = [];
  Customer? customer;
  Coupon? appliedCoupon;
  String payment = 'cod';
  final ship = ShipState();

  static const _storeKey = 'drip_store_v1';
  static const _cartKey = 'drip_cart_v1';
  static const _favKey = 'drip_fav_v1';
  static const _customerKey = 'drip_customer_v1';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      final s = _prefs.getString(_storeKey);
      if (s != null) _applyPayload(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {}
    try {
      final c = _prefs.getString(_cartKey);
      if (c != null) cart = (jsonDecode(c) as List).map(CartItem.fromJson).whereType<CartItem>().toList();
    } catch (_) {}
    try {
      final f = _prefs.getString(_favKey);
      if (f != null) favorites = (jsonDecode(f) as List).map((e) => e.toString()).toList();
    } catch (_) {}
    try {
      final c = _prefs.getString(_customerKey);
      if (c != null) customer = Customer.fromJson(jsonDecode(c));
    } catch (_) {}
    ready = true;
    notifyListeners();
    unawaited(sync());
  }

  void _applyPayload(Map<String, dynamic> p) {
    Map<String, dynamic> m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    settings = m(p['settings']);
    theme = m(p['theme']);
    hero = m(p['hero']);
    promo = m(p['promo']);
    kit = m(p['kit']);
    paymentBanner = m(p['paymentBanner']);
    final cats = p['categories'];
    if (cats is List) {
      categories = cats.whereType<Map>().map((e) => Category.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    final prods = p['products'];
    if (prods is List) {
      products = prods.whereType<Map>().map((e) => Product(Map<String, dynamic>.from(e))).where((e) => e.id.isNotEmpty).toList();
    }
  }

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    try {
      final payload = await Api.fetchStore();
      if (payload != null) {
        _applyPayload(payload);
        await _prefs.setString(_storeKey, jsonEncode(payload));
        _refreshCartFromStore();
      }
    } catch (_) {
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  bool get hasData => products.isNotEmpty;

  // ---------------- الإعدادات ----------------
  String get whatsapp => strOf(settings['whatsapp'], AppConfig.defaultWhatsapp).replaceAll(RegExp(r'\D'), '');
  String get phoneDisplay => strOf(settings['phoneDisplay'], AppConfig.defaultPhoneDisplay);
  String get instagramUrl {
    final u = strOf(settings['instagramUrl']);
    return u.startsWith('https://') ? u : AppConfig.defaultInstagram;
  }

  String get shamAccount => strOf(settings['shamCashAccount'], AppConfig.defaultShamAccount);
  String get shamCode => strOf(settings['shamCashCode'], AppConfig.defaultShamCode);
  String get shamQr => strOf(settings['shamCashQr']);
  bool get wadilyEnabled => settings['wadilyEnabled'] == true;

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---------------- العملة ----------------
  int get adminSypRate {
    final r = numOf(settings['sypRate']);
    return r > 0 ? r.round() : 0;
  }

  /// الليرة السورية الجديدة (بعد حذف صفرين)
  double get newSypRate {
    final r = adminSypRate;
    if (r == 0) return 0;
    return r >= 1000 ? r / 100 : r.toDouble();
  }

  String fmtSYP(num usd) {
    final rate = newSypRate;
    if (rate == 0) return '';
    return '${groupDigits((usd.toDouble() * rate).round())} ل.س';
  }

  /// توصيل دمشق وريفها: كل الأسعار بالليرة السورية
  bool get isLocalSypMode => ship.mode != 'governorates' && adminSypRate > 0;
  String money(num usd) => isLocalSypMode ? fmtSYP(usd) : fmtUSD(usd);

  double convertToUSD(num amount, String currency, bool isNewSYP) {
    final a = amount.toDouble();
    if (a <= 0) return 0;
    if (currency.toUpperCase() == 'USD') return double.parse(a.toStringAsFixed(2));
    final rate = adminSypRate;
    if (rate <= 0) return 0;
    double n = a;
    if (isNewSYP && rate >= 1000) {
      n = a * 100;
    } else if (!isNewSYP && rate < 1000) {
      n = a / 100;
    }
    return double.parse((n / rate).toStringAsFixed(2));
  }

  String fmtSypLabel(num amount, String currency, bool isNewSYP) {
    if (currency.toUpperCase() == 'USD') return fmtUSD(amount);
    return '${groupDigits(amount.round())}${isNewSYP ? ' ل.س جديدة' : ' ل.س'}';
  }

  // ---------------- المفضلة ----------------
  bool isFav(String id) => favorites.contains(id);
  void toggleFav(String id) {
    if (favorites.contains(id)) {
      favorites.remove(id);
      showToast('تمت الإزالة من المفضلة');
    } else {
      favorites.add(id);
      showToast('تمت الإضافة إلى المفضلة');
    }
    _prefs.setString(_favKey, jsonEncode(favorites));
    notifyListeners();
  }

  // ---------------- السلة ----------------
  void _saveCart() => _prefs.setString(_cartKey, jsonEncode(cart.map((e) => e.toJson()).toList()));

  int get cartCount => cart.fold(0, (s, x) => s + x.qty);

  int countCartUnitsForVariant(Product p, String color, String weight) {
    int sum(bool Function(CartItem) f) => cart.where(f).fold(0, (s, x) => s + x.qty);
    final w = p.optionByLabel(weight);
    if (w != null && w.hasOwnStock) return sum((x) => x.id == p.id && x.weightLabel == weight);
    if (color.isNotEmpty) {
      for (final c in p.colors) {
        if (c.name == color && c.hasOwnStock) return sum((x) => x.id == p.id && x.color == color);
      }
    }
    return sum((x) => x.id == p.id);
  }

  AddResult addToCart(String pid, {bool withOptions = false, String color = '', String weight = ''}) {
    final p = productById(pid);
    if (p == null) return const AddResult(message: 'المنتج غير متوفر');
    if (!withOptions && p.needsChoice) {
      if (p.effectiveStock() <= 0) return const AddResult(message: 'نفدت الكمية لهذا المنتج حالياً');
      return const AddResult(needsChoice: true);
    }
    final avail = p.effectiveStock(color, weight);
    if (avail <= 0) {
      return AddResult(message: color.isNotEmpty || weight.isNotEmpty ? 'نفدت الكمية من الخيار المختار حالياً' : 'نفدت الكمية لهذا المنتج حالياً');
    }
    final unitPrice = p.unitPrice(weight);
    final key = [p.id, color, weight].join('::');
    if (countCartUnitsForVariant(p, color, weight) >= avail) return const AddResult(message: 'وصلت للحد الأقصى المتاح في المخزون');
    final existing = cart.where((x) => x.cartKey == key).toList();
    if (existing.isNotEmpty) {
      existing.first.qty += 1;
    } else {
      cart.add(CartItem(
        id: p.id,
        cartKey: key,
        name: p.name,
        price: unitPrice,
        image: p.image,
        qty: 1,
        color: color,
        weightLabel: weight,
        weightKg: p.unitWeight(weight),
      ));
    }
    _saveCart();
    _afterCartChange();
    return AddResult(ok: true, title: [p.name, color, weight].where((e) => e.isNotEmpty).join(' — '), price: unitPrice, image: p.image);
  }

  AddResult addFeaturedKit() {
    final existing = cart.where((x) => x.id == 'featured_kit').toList();
    final price = numOf(kit['price']);
    if (existing.isNotEmpty) {
      existing.first.qty += 1;
    } else {
      cart.add(CartItem(id: 'featured_kit', cartKey: 'featured_kit', name: strOf(kit['title']), price: price, image: safeImageUrl(kit['image']), qty: 1));
    }
    _saveCart();
    _afterCartChange();
    return AddResult(ok: true, title: strOf(kit['title']), price: price, image: safeImageUrl(kit['image']));
  }

  void updateQty(String cartKey, int delta) {
    final idx = cart.indexWhere((x) => x.cartKey == cartKey);
    if (idx == -1) return;
    final item = cart[idx];
    if (item.bundle.isNotEmpty) {
      if (delta < 0) removeBundle(item.bundle);
      return;
    }
    if (delta > 0) {
      final p = productById(item.id);
      if (p != null) {
        final avail = p.effectiveStock(item.color, item.weightLabel);
        if (countCartUnitsForVariant(p, item.color, item.weightLabel) >= avail) {
          showToast('وصلت للحد الأقصى المتاح في المخزون');
          return;
        }
      }
    }
    item.qty += delta;
    if (item.qty <= 0) cart.removeAt(idx);
    _saveCart();
    _afterCartChange();
  }

  void removeBundle(String tag) {
    cart.removeWhere((x) => x.bundle == tag);
    _saveCart();
    _afterCartChange();
  }

  void clearCart() {
    cart = [];
    appliedCoupon = null;
    _saveCart();
    notifyListeners();
  }

  void _afterCartChange() {
    notifyListeners();
    if (ship.mode == 'governorates' && ship.neighbourhoodId != null && ship.hasService) {
      unawaited(calculateBabelPrice());
    }
  }

  void _refreshCartFromStore() {
    var changed = false;
    cart = cart.where((item) {
      if (item.id == 'featured_kit') {
        final kp = numOf(kit['price']);
        if (kp > 0 && kp != item.price) {
          item.price = kp;
          changed = true;
        }
        return true;
      }
      final p = productById(item.id);
      if (p == null) {
        changed = true;
        return false;
      }
      if (item.weightLabel.isNotEmpty && p.optionByLabel(item.weightLabel) == null) {
        changed = true;
        return false;
      }
      final unit = p.unitPrice(item.weightLabel);
      if (unit > 0 && unit != item.price) {
        item.price = unit;
        changed = true;
      }
      return true;
    }).toList();
    if (changed) _saveCart();
  }

  double get cartWeightKg {
    final w = cart.fold<double>(0, (s, item) {
      final p = productById(item.id);
      final unit = item.weightKg > 0 ? item.weightKg : (p?.weightKg ?? 0.25);
      return s + unit * item.qty;
    });
    return max(0.03, double.parse(w.toStringAsFixed(2)));
  }

  // =====================================================================
  // بكج على ذوقك
  // =====================================================================
  static const kbSteps = [
    KitStep('dripper', 'القمع', 'اختر قمعك', 'هذا القمع'),
    KitStep('grinder', 'المطحنة', 'اختر مطحنتك', 'هذه المطحنة'),
    KitStep('scale', 'الميزان', 'اختر ميزانك', 'هذا الميزان'),
    KitStep('server', 'السيرفر', 'اختر السيرفر', 'هذا السيرفر'),
    KitStep('kettle', 'إبريق الصب', 'اختر إبريق الصب', 'هذا الإبريق'),
  ];
  final Map<String, KitSel> kbSel = {};
  String kbActive = 'dripper';

  String? roleOfCategory(Category? cat) {
    if (cat == null) return null;
    final id = cat.id, n = cat.name;
    if (id == 'cat_drippers' || RegExp('(قمع|أقماع|اقماع)').hasMatch(n)) return 'dripper';
    if (id == 'cat_grinders' || RegExp('(طاحون|طواحين|مطحن|مطاحن)').hasMatch(n)) return 'grinder';
    if (id == 'cat_kettles' || RegExp('(ابريق|إبريق|أباريق|اباريق|غلاي)').hasMatch(n)) return 'kettle';
    if (RegExp('سيرفر').hasMatch(n)) return 'server';
    if (id == 'cat_cups' || RegExp('(كوب|أكواب|اكواب|فنجان|فناجين)').hasMatch(n)) return 'cup';
    if (RegExp('(ميزان|موازين)').hasMatch(n)) return 'scale';
    return null;
  }

  String? roleOfProduct(Product? p) => p == null ? null : roleOfCategory(categoryById(p.categoryId));

  List<Product> kbProducts(String role) => products.where((p) => roleOfProduct(p) == role).toList();

  double get kbPercent {
    final v = numOf(settings['kitBundlePercent'], double.nan);
    return (v.isFinite && v >= 0) ? min(30.0, v) : 10.0;
  }

  String get kbPercentLabel {
    final v = kbPercent;
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  List<KitStep> get kbAvailableSteps => kbSteps.where((s) => kbProducts(s.role).isNotEmpty).toList();

  Product? kbSelProduct(String role) {
    final s = kbSel[role];
    return s == null ? null : productById(s.id);
  }

  bool kbSelComplete(String role) {
    final s = kbSel[role];
    final p = kbSelProduct(role);
    if (s == null || p == null) return false;
    if (p.colors.isNotEmpty && s.color.isEmpty) return false;
    if (p.options.isNotEmpty && s.weight.isEmpty) return false;
    return p.effectiveStock(s.color, s.weight) > 0;
  }

  String kbCutoutUrl(Product p) {
    final f = kbCut[p.id];
    if (f == null) return '';
    return p.image.endsWith(f) ? '${AppConfig.siteUrl}/assets/kit/${p.id}.webp' : '';
  }

  void kbChoose(String role, String pid, String color, String weight) {
    kbSel[role] = KitSel(pid, color, weight);
    final next = kbAvailableSteps.where((s) => !kbSelComplete(s.role)).toList();
    if (next.isNotEmpty) kbActive = next.first.role;
    notifyListeners();
  }

  ({double sum, double disc, double total}) kbTotals() {
    double sum = 0;
    for (final st in kbAvailableSteps) {
      final p = kbSelProduct(st.role), s = kbSel[st.role];
      if (p != null && s != null) sum += p.unitPrice(s.weight);
    }
    final disc = double.parse((sum * kbPercent / 100).toStringAsFixed(2));
    return (sum: double.parse(sum.toStringAsFixed(2)), disc: disc, total: double.parse((sum - disc).toStringAsFixed(2)));
  }

  bool get kbReady {
    final steps = kbAvailableSteps;
    return steps.isNotEmpty && steps.every((s) => kbSelComplete(s.role));
  }

  AddResult kbAddToCart() {
    final steps = kbAvailableSteps;
    if (!kbReady) return const AddResult(message: 'كمّل اختيار قطع البكج أولاً');
    for (final s in steps) {
      final p = kbSelProduct(s.role)!, sel = kbSel[s.role]!;
      if (countCartUnitsForVariant(p, sel.color, sel.weight) >= p.effectiveStock(sel.color, sel.weight)) {
        return AddResult(message: 'الكمية المتاحة من "${p.name}" موجودة بالسلة مسبقاً');
      }
    }
    final rnd = Random();
    final tag = 'kb${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${List.generate(4, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[rnd.nextInt(36)]).join()}';
    for (final s in steps) {
      final p = kbSelProduct(s.role)!, sel = kbSel[s.role]!;
      cart.add(CartItem(
        id: p.id,
        cartKey: [p.id, sel.color, sel.weight, tag].join('::'),
        name: p.name,
        price: p.unitPrice(sel.weight),
        image: p.image,
        qty: 1,
        color: sel.color,
        weightLabel: sel.weight,
        weightKg: p.unitWeight(sel.weight),
        bundle: tag,
      ));
    }
    _saveCart();
    _afterCartChange();
    final t = kbTotals();
    final img = (kbSelProduct('dripper') ?? kbSelProduct(steps.first.role))!.image;
    return AddResult(ok: true, title: 'بكج التقطير الخاص بك (خصم $kbPercentLabel%)', price: t.total, image: img);
  }

  /// خصم البكج داخل السلة — نفس قاعدة السيرفر
  double get kbCartBundleDiscount {
    final groups = <String, List<CartItem>>{};
    for (final x in cart) {
      if (x.bundle.isNotEmpty) groups.putIfAbsent(x.bundle, () => []).add(x);
    }
    int need(String r) => kbProducts(r).isNotEmpty ? 1 : 0;
    double disc = 0;
    for (final items in groups.values) {
      final roles = items.map((x) => roleOfProduct(productById(x.id))).toList();
      int count(String r) => roles.where((x) => x == r).length;
      final ok = items.every((x) => x.qty == 1) &&
          count('dripper') == 1 &&
          count('grinder') == 1 &&
          count('scale') == 1 &&
          count('server') == need('server') &&
          count('kettle') == need('kettle') &&
          count('cup') == 0 &&
          roles.every((r) => r != null);
      if (!ok) continue;
      final sum = items.fold<double>(0, (s, x) => s + x.price);
      disc += double.parse((sum * kbPercent / 100).toStringAsFixed(2));
    }
    return double.parse(disc.toStringAsFixed(2));
  }

  // =====================================================================
  // المجاميع
  // =====================================================================
  double get codFeeUsd {
    final v = numOf(settings['babelCodFeeUsd'], double.nan);
    return (v.isFinite && v >= 0) ? min(20.0, v) : 1.0;
  }

  double get currentCodFee => cart.isNotEmpty && ship.mode == 'governorates' && payment != 'shamcash' ? codFeeUsd : 0;

  Map<String, dynamic>? get selectedWadily {
    for (final s in ship.wServices) {
      if (strOf(s['serviceId']) == ship.wSelectedId) return s;
    }
    return null;
  }

  double wadilyUsd(Map<String, dynamic>? s) => s == null ? 0 : convertToUSD(numOf(s['fee']), 'SYP', ship.wIsNewSYP);

  ({double subtotal, double discount, double shipping, double codFee, double total, int items}) get totals {
    final subtotal = double.parse(cart.fold<double>(0, (s, x) => s + x.price * x.qty).toStringAsFixed(2));
    final items = cartCount;
    double d = 0;
    final c = appliedCoupon;
    if (c != null && items >= (c.minItems < 1 ? 1 : c.minItems)) {
      d = c.type == 'percent' ? subtotal * c.value / 100 : min(subtotal, c.value);
    }
    d += kbCartBundleDiscount;
    final discount = double.parse(min(subtotal, max(0.0, d)).toStringAsFixed(2));
    double sh = 0;
    if (cart.isNotEmpty) {
      if (ship.mode == 'governorates') {
        sh = ship.calculated ? ship.usdEquivalent : 0.0;
      } else if (wadilyEnabled) {
        sh = wadilyUsd(selectedWadily);
      } else {
        final fee = numOf(settings['shippingFee'], 0);
        sh = fee >= 0 ? fee : 0.0;
      }
    }
    final shipping = double.parse(max(0.0, sh).toStringAsFixed(2));
    final cod = double.parse(currentCodFee.toStringAsFixed(2));
    final total = double.parse(max(0.0, subtotal - discount + shipping + cod).toStringAsFixed(2));
    return (subtotal: subtotal, discount: discount, shipping: shipping, codFee: cod, total: total, items: items);
  }

  String get shippingLabel {
    final t = totals;
    if (ship.mode == 'governorates') {
      return ship.calculated ? fmtSypLabel(ship.price, ship.currency, ship.isNewSYP) : 'يُحسب حسب الحي';
    }
    if (wadilyEnabled && selectedWadily == null) return 'حسب موقعك';
    return t.shipping == 0 ? 'مجاني' : money(t.shipping);
  }

  // ---------------- كود الخصم ----------------
  Future<(bool, String)> applyCoupon(String raw) async {
    final code = raw.trim().toUpperCase();
    if (code.isEmpty) {
      appliedCoupon = null;
      notifyListeners();
      return (true, '');
    }
    try {
      final data = await Api.rpc('validate_drip_coupon', {'p_code': code, 'p_items': cartCount});
      if (data is Map && data['valid'] == true) {
        appliedCoupon = Coupon(strOf(data['code'], code), strOf(data['type']), numOf(data['value']), intOf(data['min_items'], 1));
        notifyListeners();
        final c = appliedCoupon!;
        return (true, 'تم تطبيق كود ${c.code} (${c.type == 'percent' ? '${fmtNum(c.value)}%' : money(c.value)} خصم)');
      }
      appliedCoupon = null;
      notifyListeners();
      return (false, data is Map ? strOf(data['reason'], 'كود الخصم غير صالح أو منتهي الصلاحية.') : 'كود الخصم غير صالح أو منتهي الصلاحية.');
    } catch (_) {
      appliedCoupon = null;
      notifyListeners();
      return (false, 'تعذّر التحقق من الكود حالياً، تحقق من الاتصال وحاول مجدداً');
    }
  }

  static String fmtNum(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  // =====================================================================
  // التوصيل والشحن
  // =====================================================================
  void setPayment(String m) {
    payment = m == 'shamcash' ? 'shamcash' : 'cod';
    notifyListeners();
  }

  Future<void> setDeliveryMode(String mode) async {
    ship.mode = mode == 'governorates' ? 'governorates' : 'local';
    notifyListeners();
    if (ship.mode == 'governorates') {
      if (ship.cities.isEmpty) await loadBabelCities();
      if (ship.neighbourhoodId != null && ship.hasService) await calculateBabelPrice();
    } else {
      if (wadilyEnabled && ship.lat != null && ship.wQuoteId.isEmpty) unawaited(fetchWadilyQuote());
    }
  }

  void setBabelDeliveryType(String t) {
    ship.deliveryType = t == 'branch' ? 'branch' : 'address';
    notifyListeners();
    if (ship.mode == 'governorates' && ship.neighbourhoodId != null && ship.hasService) unawaited(calculateBabelPrice());
  }

  List<Map<String, dynamic>> _listOf(dynamic v) => v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];

  Future<void> loadBabelCities() async {
    ship.citiesLoading = true;
    ship.alert = '';
    notifyListeners();
    try {
      final d = await Api.babel('/getCities');
      ship.cities = _listOf(d['cities']);
    } catch (e) {
      ship.alert = e.toString();
    }
    ship.citiesLoading = false;
    notifyListeners();
  }

  Future<void> onBabelCity(int? id) async {
    ship.gpsDetected = '';
    ship.cityId = id;
    ship.cityName = strOf(ship.cities.firstWhere((c) => intOf(c['id']) == id, orElse: () => {})['name']);
    ship.areaId = null;
    ship.areaName = '';
    ship.neighbourhoodId = null;
    ship.neighbourhoodName = '';
    ship.areas = [];
    ship.neighbourhoods = [];
    ship.hasService = true;
    ship.resetBabelPrice();
    ship.alert = '';
    if (id == null) {
      notifyListeners();
      return;
    }
    ship.areasLoading = true;
    notifyListeners();
    try {
      final d = await Api.babel('/getAreas', {'cityID': id});
      ship.areas = _listOf(d['areas']);
    } catch (e) {
      ship.alert = e.toString();
    }
    ship.areasLoading = false;
    notifyListeners();
  }

  Future<void> onBabelArea(int? id) async {
    ship.gpsDetected = '';
    ship.areaId = id;
    ship.areaName = strOf(ship.areas.firstWhere((c) => intOf(c['id']) == id, orElse: () => {})['name']);
    ship.neighbourhoodId = null;
    ship.neighbourhoodName = '';
    ship.neighbourhoods = [];
    ship.hasService = true;
    ship.resetBabelPrice();
    ship.alert = '';
    if (id == null) {
      notifyListeners();
      return;
    }
    ship.nbLoading = true;
    notifyListeners();
    try {
      final d = await Api.babel('/getNeighbourhoods', {'areaID': id});
      ship.neighbourhoods = _listOf(d['neighbourhoods']);
    } catch (e) {
      ship.alert = e.toString();
    }
    ship.nbLoading = false;
    notifyListeners();
  }

  Future<void> onBabelNeighbourhood(int? id) async {
    ship.gpsDetected = '';
    ship.neighbourhoodId = id;
    final nb = ship.neighbourhoods.firstWhere((n) => intOf(n['id']) == id, orElse: () => {});
    ship.neighbourhoodName = strOf(nb['name']);
    ship.hasService = nb.isEmpty ? true : nb['hasService'] != false;
    ship.resetBabelPrice();
    ship.alert = '';
    if (id == null) {
      notifyListeners();
      return;
    }
    if (!ship.hasService) {
      ship.alert = 'عذراً، هذا الحي خارج نطاق خدمة الشحن عبر بابل إكسبريس حالياً. يرجى اختيار حي آخر قريب.';
      notifyListeners();
      return;
    }
    await calculateBabelPrice();
  }

  Future<void> resolveBabelByCoords(double lat, double lng) async {
    ship.alert = '';
    ship.loading = true;
    notifyListeners();
    try {
      final d = await Api.babel('/findNeighbourhoodByCoordinates', {
        'coordinates': {'lat': lat, 'lng': lng}
      });
      final nb = d['neighbourhood'];
      if (nb is! Map || nb['id'] == null) {
        ship.loading = false;
        ship.alert = 'لم يتم العثور على حي مطابق لإحداثيات موقعك. يرجى اختيار المحافظة والحي يدوياً.';
        notifyListeners();
        return;
      }
      ship.neighbourhoodId = intOf(nb['id']);
      ship.neighbourhoodName = strOf(nb['name']);
      ship.hasService = nb['hasService'] != false;
      if (!ship.hasService) {
        ship.loading = false;
        ship.resetBabelPrice();
        ship.alert = 'تم تحديد الحي (${ship.neighbourhoodName}) لكنه خارج نطاق خدمة بابل إكسبريس حالياً.';
        notifyListeners();
        return;
      }
      ship.gpsDetected = 'تم تحديد الحي عبر GPS: ${ship.neighbourhoodName}';
      ship.loading = false;
      await calculateBabelPrice();
      showToast('تم تحديد الحي وحساب أجرة الشحن بنجاح');
    } catch (e) {
      ship.loading = false;
      ship.alert = e.toString();
      notifyListeners();
    }
  }

  void clearBabelGps() {
    ship.gpsDetected = '';
    ship.neighbourhoodId = null;
    ship.neighbourhoodName = '';
    ship.hasService = true;
    ship.resetBabelPrice();
    ship.alert = '';
    notifyListeners();
  }

  double get babelSurchargeSyp {
    final v = numOf(settings['babelSurchargeSyp'], double.nan);
    return (v.isFinite && v >= 0) ? v : 15000.0;
  }

  double _surchargeInUnits(String currency, bool isNewSYP) {
    final s = babelSurchargeSyp;
    if (currency.toUpperCase() == 'USD') {
      final rate = adminSypRate;
      if (rate == 0) return 0;
      return (rate >= 1000 ? s : s / 100) / rate;
    }
    return isNewSYP ? s / 100 : s;
  }

  Future<void> calculateBabelPrice() async {
    if (ship.neighbourhoodId == null || !ship.hasService) return;
    ship.loading = true;
    ship.calculated = false;
    ship.alert = '';
    notifyListeners();
    try {
      final d = await Api.babel('/calculatePrice', {
        'delivery': {
          'receiver': {
            'neighbourhood': {'id': ship.neighbourhoodId}
          },
          'type': 'box',
          'parts': [
            {'weight': cartWeightKg}
          ],
          'deliveryType': ship.deliveryType == 'branch' ? 'hub' : 'address',
          'payer': 'receiver',
        }
      });
      final price = numOf(d['price'], double.nan);
      if (!price.isFinite || price < 0) throw ApiError('تعذر قراءة أجرة الشحن من الخادم');
      final q = d['quote_id'];
      if (q is! String || q.isEmpty) throw ApiError('تعذر تثبيت تسعيرة الشحن، يرجى المحاولة مجدداً');
      ship.quoteId = q;
      ship.basePrice = price;
      ship.currency = strOf(d['currency'], 'SYP');
      ship.isNewSYP = d['isNewSYP'] == true;
      ship.surcharge = _surchargeInUnits(ship.currency, ship.isNewSYP);
      ship.price = price + ship.surcharge;
      ship.usdEquivalent = convertToUSD(ship.price, ship.currency, ship.isNewSYP);
      ship.calculated = true;
    } catch (e) {
      ship.resetBabelPrice();
      ship.alert = e.toString();
    }
    ship.loading = false;
    notifyListeners();
  }

  // ---------------- الموقع + وديلي ----------------
  Timer? _wTimer;
  void setLocation(double lat, double lng) {
    ship.lat = double.parse(lat.toStringAsFixed(6));
    ship.lng = double.parse(lng.toStringAsFixed(6));
    notifyListeners();
    if (wadilyEnabled && ship.mode != 'governorates') {
      _wTimer?.cancel();
      _wTimer = Timer(const Duration(milliseconds: 500), () => fetchWadilyQuote());
    }
  }

  void clearLocation() {
    ship.lat = null;
    ship.lng = null;
    ship.wQuoteId = '';
    ship.wServices = [];
    ship.wSelectedId = '';
    ship.wError = '';
    notifyListeners();
  }

  Future<void> fetchWadilyQuote() async {
    if (!wadilyEnabled || ship.mode == 'governorates') return;
    final lat = ship.lat, lng = ship.lng;
    if (lat == null || lng == null) return;
    final seq = ++ship.wSeq;
    final prevKind = strOf(selectedWadily?['kind']);
    ship.wLoading = true;
    ship.wError = '';
    notifyListeners();
    try {
      final d = await Api.wadilyQuote(lat, lng);
      if (seq != ship.wSeq) return;
      ship.wQuoteId = strOf(d['quoteId']);
      ship.wIsNewSYP = d['isNewSYP'] != false;
      ship.wServices = _listOf(d['services']);
      Map<String, dynamic>? keep;
      for (final s in ship.wServices) {
        if (strOf(s['kind']) == prevKind && prevKind.isNotEmpty) keep = s;
      }
      keep ??= ship.wServices.where((s) => s['kind'] == 'instant').firstOrNull ?? ship.wServices.firstOrNull;
      ship.wSelectedId = keep == null ? '' : strOf(keep['serviceId']);
    } catch (e) {
      if (seq != ship.wSeq) return;
      ship.wQuoteId = '';
      ship.wServices = [];
      ship.wSelectedId = '';
      ship.wError = e.toString();
    } finally {
      if (seq == ship.wSeq) {
        ship.wLoading = false;
        notifyListeners();
      }
    }
  }

  void selectWadily(String id) {
    if (!ship.wServices.any((s) => strOf(s['serviceId']) == id)) return;
    ship.wSelectedId = id;
    notifyListeners();
  }

  // =====================================================================
  // تأكيد الطلب — السيرفر يحسب كل الأسعار
  // =====================================================================
  Future<OrderResult> submitOrder({
    required String name,
    required String phone,
    required String localCity,
    required String localAddress,
    required String govAddress,
    required String notes,
    String receiptDataUrl = '',
  }) async {
    if (cart.isEmpty) return const OrderResult(error: 'سلة التسوق فارغة حالياً');
    if (name.trim().isEmpty || phone.trim().isEmpty) return const OrderResult(error: 'يرجى إدخال الاسم الكامل ورقم الهاتف');
    final isGov = ship.mode == 'governorates';
    if (isGov) {
      if (ship.neighbourhoodId == null || !ship.hasService || !ship.calculated) {
        return const OrderResult(error: 'يرجى اختيار حي مشمول بالخدمة لحساب أجرة الشحن عبر بابل إكسبريس أولاً');
      }
      if (ship.deliveryType != 'branch' && govAddress.trim().isEmpty) return const OrderResult(error: 'يرجى إدخال العنوان التفصيلي للشحن');
      if (ship.quoteId.isEmpty) return const OrderResult(error: 'يرجى إعادة اختيار الحي لحساب أجرة الشحن');
    } else {
      if (localAddress.trim().isEmpty) return const OrderResult(error: 'يرجى إدخال العنوان التفصيلي للتوصيل');
      if (ship.lat == null || ship.lng == null) return const OrderResult(error: 'تحديد موقعك على الخريطة إجباري للتوصيل داخل دمشق وريفها');
      if (wadilyEnabled && (ship.wQuoteId.isEmpty || selectedWadily == null)) {
        if (!ship.wLoading) unawaited(fetchWadilyQuote());
        return OrderResult(error: ship.wLoading ? 'لحظة… جارِ حساب سعر التوصيل' : 'اختر نوع التوصيل (فوري أو توفيري)');
      }
    }
    final payMethod = payment == 'shamcash' ? 'shamcash' : 'cod';
    if (payMethod == 'shamcash' && receiptDataUrl.isEmpty) return const OrderResult(error: 'يرجى إرفاق صورة وصل التحويل أولاً');

    String receiptPath = '';
    if (payMethod == 'shamcash') {
      try {
        receiptPath = await Api.uploadReceipt(receiptDataUrl);
      } catch (e) {
        return OrderResult(error: e.toString());
      }
    }
    final govAddr = govAddress.trim().isNotEmpty ? govAddress.trim() : (ship.deliveryType == 'branch' ? 'استلام من الفرع' : '');
    final addressParts = isGov ? [ship.areaName, ship.neighbourhoodName, govAddr].where((e) => e.isNotEmpty).toList() : [localAddress.trim()];
    final usedWadily = selectedWadily;
    final payload = {
      'customer_name': name.trim(),
      'phone': phone.trim(),
      'city': isGov ? (ship.cityName.trim().isEmpty ? 'محافظات' : ship.cityName.trim()) : (localCity.isEmpty ? 'دمشق' : localCity),
      'address': addressParts.join(' - '),
      'location_lat': ship.lat,
      'location_lng': ship.lng,
      'notes': notes.trim(),
      'payment_method': payMethod,
      'receipt_path': receiptPath,
      'coupon_code': appliedCoupon?.code ?? '',
      'is_governorates': isGov,
      'delivery_type': isGov ? (ship.deliveryType == 'branch' ? 'branch' : 'address') : 'address',
      'babel_neighbourhood_id': isGov ? ship.neighbourhoodId : null,
      'shipping_quote_id': isGov ? ship.quoteId : '',
      'wadily_quote_id': !isGov && wadilyEnabled ? ship.wQuoteId : '',
      'wadily_service_id': !isGov && wadilyEnabled ? ship.wSelectedId : '',
      'items': cart
          .map((x) => {'id': x.id, 'qty': x.qty.clamp(1, 99), 'color': x.color, 'weight_label': x.weightLabel, 'bundle': x.bundle})
          .toList(),
    };
    final snapshot = cart.map((x) => {'name': x.name, 'qty': x.qty, 'price': x.price, 'color': x.color, 'weight_label': x.weightLabel}).toList();
    try {
      final (code, data) = await Api.rpcRaw('submit_drip_order', {'p_order': payload});
      if (code >= 200 && code < 300 && data is Map && data['ok'] == true && data['id'] != null) {
        final orderId = strOf(data['id']);
        final total = numOf(data['total']);
        Api.notifyPush({'type': 'new_order', 'orderId': orderId});
        final invoice = {
          'id': orderId,
          'order_date': strOf(data['order_date'], DateTime.now().toIso8601String().substring(0, 10)),
          'customer_name': payload['customer_name'],
          'phone': payload['phone'],
          'city': payload['city'],
          'address': payload['address'],
          'is_governorates': isGov,
          'payment_method': payMethod,
          'status': 'new',
          'items': snapshot,
          'subtotal': numOf(data['subtotal']),
          'discount': numOf(data['discount']),
          'shipping': numOf(data['shipping']),
          'cod_fee': numOf(data['cod_fee']),
          'total': total,
          'shipping_label': usedWadily != null ? strOf(usedWadily['label'], 'وديلي') : (isGov ? 'بابل إكسبريس' : ''),
        };
        cart = [];
        appliedCoupon = null;
        _saveCart();
        ship.quoteId = '';
        ship.calculated = false;
        ship.wQuoteId = '';
        ship.wServices = [];
        ship.wSelectedId = '';
        notifyListeners();
        unawaited(Future.delayed(const Duration(milliseconds: 1500), sync));
        unawaited(linkOrderToCustomer(orderId, payload['phone'] as String));
        return OrderResult(ok: true, orderId: orderId, total: total, isGov: isGov, payMethod: payMethod, invoice: invoice);
      }
      final err = data is Map ? strOf(data['error'] ?? data['message'], 'خطأ من الخادم (HTTP $code)') : 'خطأ من الخادم (HTTP $code)';
      if (isGov && RegExp('تسعيرة|أجرة الشحن|وزن السلة').hasMatch(err)) {
        ship.calculated = false;
        ship.quoteId = '';
        unawaited(calculateBabelPrice());
      }
      if (!isGov && RegExp('سعر التوصيل|موقع التوصيل|نوع التوصيل').hasMatch(err)) {
        ship.wQuoteId = '';
        unawaited(fetchWadilyQuote());
      }
      if (RegExp('كود الخصم').hasMatch(err)) appliedCoupon = null;
      unawaited(sync());
      notifyListeners();
      return OrderResult(error: err);
    } catch (_) {
      return const OrderResult(error: 'خطأ في الاتصال بالخادم، تحقق من الإنترنت وحاول مجدداً');
    }
  }

  // =====================================================================
  // حساب الزبون
  // =====================================================================
  void setCustomer(Customer? c) {
    customer = c;
    if (c == null) {
      _prefs.remove(_customerKey);
    } else {
      _prefs.setString(_customerKey, jsonEncode(c.toJson()));
    }
    notifyListeners();
  }

  Future<dynamic> customerRpc(String fn, Map<String, dynamic> args) => Api.rpc(fn, args);

  /// بعد نجاح الطلب: ينشئ الحساب أو يضيف الطلب إليه. بيرجع true أو رسالة خطأ
  Future<Object> linkOrderToCustomer(String orderId, String phone) async {
    final cur = customer;
    try {
      final r = await customerRpc('customer_link_order', {'p_token': cur?.token, 'p_order_id': orderId, 'p_phone': phone});
      if (r is Map && r['ok'] == true) {
        final token = strOf(r['token'], cur?.token ?? '');
        final c = Customer.fromJson({'token': token, 'name': strOf(r['name']), 'phone': strOf(r['phone'])});
        if (c != null) setCustomer(c);
        final state = strOf(r['state']);
        if (state == 'created' || state == 'logged_in') {
          Future.delayed(const Duration(milliseconds: 2600), () {
            showToast(state == 'created' ? 'انعملك حساب باسمك ورقمك، وطلبك محفوظ فيه ✅' : 'دخلت لحسابك تلقائياً، وطلبك محفوظ فيه ✅');
          });
        }
        return true;
      }
      return r is Map && r['error'] != null ? strOf(r['error']) : false;
    } catch (_) {
      return false;
    }
  }

  Future<void> logout() async {
    final c = customer;
    if (c != null) {
      try {
        await customerRpc('customer_logout', {'p_token': c.token});
      } catch (_) {}
    }
    setCustomer(null);
    showToast('تم تسجيل الخروج من هذا الجهاز');
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
