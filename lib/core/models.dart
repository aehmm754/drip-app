// نماذج البيانات — نفس شكل بيانات المتجر بـ drip_store_public.payload

double numOf(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  final p = double.tryParse(v.toString().trim());
  return (p == null || p.isNaN || p.isInfinite) ? fallback : p;
}

int intOf(dynamic v, [int fallback = 0]) => numOf(v, fallback.toDouble()).truncate();

String strOf(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();

bool _hasNum(dynamic v) {
  if (v == null) return false;
  if (v is String && v.trim().isEmpty) return false;
  final d = v is num ? v.toDouble() : double.tryParse(v.toString().trim());
  return d != null && d.isFinite;
}

/// رابط صورة آمن: https فقط، أو مسار من الموقع (/assets/...)
String safeImageUrl(dynamic raw) {
  final s = strOf(raw).trim();
  if (s.isEmpty) return '';
  if (s.startsWith('https://')) return s;
  if (RegExp(r'^/(assets/)?[A-Za-z0-9._/-]+\.(png|jpe?g|webp)$').hasMatch(s)) return 'https://dripsyr.com$s';
  if (s.startsWith('data:image/')) return s;
  return '';
}

class ProductColor {
  final String name;
  final String hex;
  final int stock;
  final bool hasOwnStock;
  ProductColor(this.name, this.hex, this.stock, this.hasOwnStock);
}

class WeightOption {
  final String label;
  final double price;
  final double weightKg;
  final bool hasOwnStock;
  final int ownStock;
  final String size;
  final String count;
  WeightOption({
    required this.label,
    required this.price,
    required this.weightKg,
    required this.hasOwnStock,
    required this.ownStock,
    required this.size,
    required this.count,
  });
}

class Category {
  final String id;
  final String name;
  final String image;
  Category(this.id, this.name, this.image);
  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(strOf(j['id']), strOf(j['name']), safeImageUrl(j['image']));
}

class Product {
  final Map<String, dynamic> raw;
  Product(this.raw);

  String get id => strOf(raw['id']);
  String get name => strOf(raw['name']);
  String get brand => strOf(raw['brand']).trim();
  String get categoryId => strOf(raw['categoryId']);
  double get price => numOf(raw['price']);
  double get oldPrice => numOf(raw['oldPrice']);
  int get stock => intOf(raw['stock']) < 0 ? 0 : intOf(raw['stock']);
  String get desc => strOf(raw['desc']).trim();
  String get image => safeImageUrl(raw['image']);
  String get image2 => safeImageUrl(raw['image2']);
  bool get isDeal => raw['isDeal'] == true;
  bool get isBestSeller => raw['isBestSeller'] == true;
  bool get isNew => raw['isNew'] == true;
  double get weightKg => numOf(raw['weight_kg']) > 0 ? numOf(raw['weight_kg']) : 0.25;
  bool get hasDiscount => oldPrice > price;
  int get discountPct => hasDiscount ? ((oldPrice - price) / oldPrice * 100).round() : 0;

  List<String> get images {
    final list = <String>[];
    if (image.isNotEmpty) list.add(image);
    if (image2.isNotEmpty && image2 != image) list.add(image2);
    return list;
  }

  List<ProductColor> get colors {
    final c = raw['colors'];
    if (c is! List) return const [];
    final out = <ProductColor>[];
    for (final x in c) {
      if (x is String) {
        out.add(ProductColor(x, '#1c1917', stock, false));
      } else if (x is Map && x['name'] != null && strOf(x['name']).isNotEmpty) {
        final own = _hasNum(x['stock']);
        final st = own ? intOf(x['stock']) : stock;
        out.add(ProductColor(strOf(x['name']), strOf(x['hex'], '#1c1917'), st < 0 ? 0 : st, own));
      }
    }
    return out;
  }

  List<WeightOption> get options {
    final w = raw['weight_options'];
    if (w is! List) return const [];
    final out = <WeightOption>[];
    for (final x in w) {
      if (x is Map && strOf(x['label']).isNotEmpty) {
        final own = _hasNum(x['stock']);
        final st = own ? intOf(x['stock']) : 0;
        out.add(WeightOption(
          label: strOf(x['label']),
          price: numOf(x['price']),
          weightKg: numOf(x['weight_kg']),
          hasOwnStock: own,
          ownStock: st < 0 ? 0 : st,
          size: strOf(x['size']),
          count: strOf(x['count']),
        ));
      }
    }
    return out;
  }

  int optionStock(WeightOption w) => w.hasOwnStock ? w.ownStock : stock;

  WeightOption? optionByLabel(String label) {
    if (label.isEmpty) return null;
    for (final o in options) {
      if (o.label == label) return o;
    }
    return null;
  }

  /// نفس ترتيب السيرفر: الوزن/المقاس ← اللون ← المنتج
  int effectiveStock([String color = '', String weight = '']) {
    final opts = options;
    if (opts.isNotEmpty) {
      if (weight.isNotEmpty) {
        final w = optionByLabel(weight);
        if (w == null) return 0;
        if (w.hasOwnStock) return w.ownStock;
      } else if (opts.any((o) => o.hasOwnStock)) {
        return opts.fold<int>(0, (s, o) => s + optionStock(o));
      }
    }
    final cs = colors;
    if (cs.isEmpty) return stock;
    if (color.isNotEmpty) {
      for (final c in cs) {
        if (c.name == color) return c.hasOwnStock ? c.stock : stock;
      }
    }
    if (cs.any((c) => c.hasOwnStock)) return cs.fold<int>(0, (s, c) => s + c.stock);
    return stock;
  }

  double unitPrice([String weight = '']) {
    final w = optionByLabel(weight);
    return (w != null && w.price > 0) ? w.price : price;
  }

  double unitWeight([String weight = '']) {
    final w = optionByLabel(weight);
    return (w != null && w.weightKg > 0) ? w.weightKg : weightKg;
  }

  bool get needsChoice => colors.isNotEmpty || options.isNotEmpty;
}

class CartItem {
  String id;
  String cartKey;
  String name;
  double price;
  String image;
  int qty;
  String color;
  String weightLabel;
  double weightKg;
  String bundle;

  CartItem({
    required this.id,
    required this.cartKey,
    required this.name,
    required this.price,
    required this.image,
    required this.qty,
    this.color = '',
    this.weightLabel = '',
    this.weightKg = 0.25,
    this.bundle = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'cartKey': cartKey,
        'name': name,
        'price': price,
        'image': image,
        'qty': qty,
        'color': color,
        'weight_label': weightLabel,
        'weight_kg': weightKg,
        if (bundle.isNotEmpty) 'bundle': bundle,
      };

  static CartItem? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = strOf(j['id']);
    if (id.isEmpty) return null;
    return CartItem(
      id: id,
      cartKey: strOf(j['cartKey'], id),
      name: strOf(j['name']),
      price: numOf(j['price']),
      image: strOf(j['image']),
      qty: intOf(j['qty'], 1).clamp(1, 99),
      color: strOf(j['color']),
      weightLabel: strOf(j['weight_label']),
      weightKg: numOf(j['weight_kg'], 0.25),
      bundle: strOf(j['bundle']),
    );
  }
}

class Customer {
  final String token;
  final String name;
  final String phone;
  Customer(this.token, this.name, this.phone);
  Map<String, dynamic> toJson() => {'token': token, 'name': name, 'phone': phone};
  static Customer? fromJson(dynamic j) {
    if (j is! Map) return null;
    final t = strOf(j['token']);
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(t)) return null;
    return Customer(t, strOf(j['name']), strOf(j['phone']));
  }
}

class Coupon {
  final String code;
  final String type;
  final double value;
  final int minItems;
  Coupon(this.code, this.type, this.value, this.minItems);
}

class PlaceResult {
  final double lat;
  final double lng;
  final String name;
  final String sub;
  final String label;
  final bool isArea;
  PlaceResult(this.lat, this.lng, this.name, this.sub, this.label, this.isArea);
}
