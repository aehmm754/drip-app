import 'package:flutter/material.dart';

import '../core/format.dart';
import '../theme.dart';

/// أنواع العمليات في السجل الموحّد.
enum EntryType { pay, collect, goods, sale, production }

extension EntryTypeX on EntryType {
  String get key => name;

  String get title {
    switch (this) {
      case EntryType.pay:
        return 'تسليم';
      case EntryType.collect:
        return 'قبض';
      case EntryType.goods:
        return 'استلام بضاعة';
      case EntryType.sale:
        return 'بيع';
      case EntryType.production:
        return 'إنتاج';
    }
  }

  /// شرح قصير يظهر تحت الزر.
  String get hint {
    switch (this) {
      case EntryType.pay:
        return 'سلّمت مصاري لحدا';
      case EntryType.collect:
        return 'قبضت مصاري من حدا';
      case EntryType.goods:
        return 'وصلتني بضاعة';
      case EntryType.sale:
        return 'بعت بلوك';
      case EntryType.production:
        return 'كم أنتجت';
    }
  }

  IconData get icon {
    switch (this) {
      case EntryType.pay:
        return Icons.arrow_upward_rounded;
      case EntryType.collect:
        return Icons.arrow_downward_rounded;
      case EntryType.goods:
        return Icons.local_shipping_rounded;
      case EntryType.sale:
        return Icons.sell_rounded;
      case EntryType.production:
        return Icons.factory_rounded;
    }
  }

  Color get color {
    switch (this) {
      case EntryType.pay:
        return AppColors.out;
      case EntryType.collect:
        return AppColors.inn;
      case EntryType.goods:
        return AppColors.goods;
      case EntryType.sale:
        return AppColors.sale;
      case EntryType.production:
        return AppColors.production;
    }
  }

  /// عنوان حقل الاسم.
  String get partyLabel {
    switch (this) {
      case EntryType.pay:
        return 'لمين سلّمت؟';
      case EntryType.collect:
        return 'من مين قبضت؟';
      case EntryType.goods:
        return 'من مين وصلت البضاعة؟';
      case EntryType.sale:
        return 'اسم الزبون';
      case EntryType.production:
        return '';
    }
  }

  bool get needsParty => this != EntryType.production;
}

EntryType entryTypeOf(String? key) {
  for (final EntryType t in EntryType.values) {
    if (t.name == key) return t;
  }
  return EntryType.pay;
}

/// فئات المصاريف والبضاعة.
class ExpenseCategory {
  const ExpenseCategory(this.key, this.title, this.icon, this.color);

  final String key;
  final String title;
  final IconData icon;
  final Color color;

  static const ExpenseCategory labor =
      ExpenseCategory('labor', 'يومية وأجور', Icons.engineering_rounded, Color(0xFF13A386));
  static const ExpenseCategory cement =
      ExpenseCategory('cement', 'شمينتو', Icons.inventory_2_rounded, Color(0xFF3F7BD8));
  static const ExpenseCategory gravel =
      ExpenseCategory('gravel', 'بحص ورمل', Icons.landscape_rounded, Color(0xFFA46A34));
  static const ExpenseCategory diesel =
      ExpenseCategory('diesel', 'مازوت', Icons.local_gas_station_rounded, Color(0xFFE04A3A));
  static const ExpenseCategory transport =
      ExpenseCategory('transport', 'نقل', Icons.local_shipping_rounded, Color(0xFF0E9BD8));
  static const ExpenseCategory maintenance =
      ExpenseCategory('maintenance', 'صيانة', Icons.build_rounded, Color(0xFF64748B));
  static const ExpenseCategory other =
      ExpenseCategory('other', 'أخرى', Icons.more_horiz_rounded, Color(0xFF8B5CF6));

  static const List<ExpenseCategory> all = <ExpenseCategory>[
    labor,
    cement,
    gravel,
    diesel,
    transport,
    maintenance,
    other,
  ];

  /// الفئات المناسبة لاستلام البضاعة.
  static const List<ExpenseCategory> goodsList = <ExpenseCategory>[
    cement,
    gravel,
    diesel,
    maintenance,
    other,
  ];

  static ExpenseCategory byKey(String? key) {
    for (final ExpenseCategory c in all) {
      if (c.key == key) return c;
    }
    return other;
  }
}

/// أنواع البلوك.
class BlockProduct {
  const BlockProduct(this.key, this.title, this.shortTitle, this.color);

  final String key;
  final String title;
  final String shortTitle;
  final Color color;

  static const BlockProduct b12 = BlockProduct('b12', 'بلوك 12', '12', Color(0xFF2F6FED));
  static const BlockProduct b15 = BlockProduct('b15', 'بلوك 15', '15', Color(0xFF0E9F87));
  static const BlockProduct hourdi = BlockProduct('hourdi', 'بلوك هوردي', 'هوردي', Color(0xFF8E5BD0));

  static const List<BlockProduct> all = <BlockProduct>[b12, b15, hourdi];

  static BlockProduct byKey(String? key) {
    for (final BlockProduct b in all) {
      if (b.key == key) return b;
    }
    return b12;
  }
}

/// من يدفع أجرة نقل البيعة.
class TransportPayer {
  TransportPayer._();

  static const String plant = 'plant';
  static const String customer = 'customer';
}

/// عملية واحدة في السجل.
class Entry {
  const Entry({
    this.id,
    required this.type,
    this.party,
    this.category,
    this.product,
    this.amount = 0,
    required this.currency,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.unitCost,
    this.truckCapacity,
    this.tripFee,
    this.trips,
    this.transportPayer,
    this.paid,
    this.settles = false,
    this.details,
    this.voiceText,
    required this.at,
  });

  final int? id;
  final EntryType type;

  /// اسم الشخص / الجهة.
  final String? party;

  /// فئة المصروف (للتسليم واستلام البضاعة).
  final String? category;

  /// نوع البلوك (للبيع والإنتاج).
  final String? product;

  /// المبلغ: للتسليم والقبض المبلغ نفسه، ولاستلام البضاعة قيمتها، وللبيع المبلغ المطلوب من الزبون.
  final double amount;
  final String currency;

  /// عدد القطع (بيع/إنتاج) أو كمية البضاعة.
  final double? quantity;

  /// وحدة كمية البضاعة (كيس، نقلة، طن...).
  final String? unit;

  final double? unitPrice;
  final double? unitCost;
  final int? truckCapacity;
  final double? tripFee;
  final int? trips;
  final String? transportPayer;

  /// المدفوع/المقبوض فوراً (للبيع واستلام البضاعة).
  final double? paid;

  /// للتسليم والقبض: true = دفعة من/على الحساب (تأثر على الرصيد)، false = مصروف/إيراد مباشر.
  final bool settles;

  final String? details;

  /// الجملة الصوتية الأصلية (إن وُجدت).
  final String? voiceText;
  final DateTime at;

  // ------------------------------------------------------------ حسابات البيع

  double get pieces => quantity ?? 0;
  double get saleValue => pieces * (unitPrice ?? 0);
  double get transportTotal => (trips ?? 0) * (tripFee ?? 0);
  bool get transportOnCustomer => transportPayer == TransportPayer.customer;

  /// المطلوب من الزبون (قيمة البلوك + النقل إذا كان على الزبون).
  double get saleTotal => saleValue + (transportOnCustomer ? transportTotal : 0);
  double get costTotal => pieces * (unitCost ?? 0);

  /// صافي ربح البيعة.
  double get profit => saleValue - costTotal - (transportOnCustomer ? 0 : transportTotal);

  /// المدفوع فعلياً لحظة العملية.
  double get paidNow {
    switch (type) {
      case EntryType.sale:
        return paid ?? saleTotal;
      case EntryType.goods:
        return paid ?? 0;
      case EntryType.pay:
      case EntryType.collect:
        return amount;
      case EntryType.production:
        return 0;
    }
  }

  /// القيمة الأساسية للعرض.
  double get value => type == EntryType.sale ? saleTotal : amount;

  /// الباقي (دين) من هذه العملية: للبيع على الزبون، وللبضاعة لصالح المورّد.
  double get remaining {
    switch (type) {
      case EntryType.sale:
        return saleTotal - paidNow;
      case EntryType.goods:
        return amount - paidNow;
      case EntryType.pay:
      case EntryType.collect:
      case EntryType.production:
        return 0;
    }
  }

  /// الأثر على رصيد الشخص: موجب = صار إلو علينا، سالب = صار عليه لنا.
  double get balanceEffect {
    switch (type) {
      case EntryType.goods:
        return amount - paidNow;
      case EntryType.pay:
        return settles ? -amount : 0;
      case EntryType.collect:
        return settles ? amount : 0;
      case EntryType.sale:
        return -(saleTotal - paidNow);
      case EntryType.production:
        return 0;
    }
  }

  /// مصاري داخلة للصندوق.
  double get cashIn {
    switch (type) {
      case EntryType.collect:
        return amount;
      case EntryType.sale:
        return paidNow;
      case EntryType.pay:
      case EntryType.goods:
      case EntryType.production:
        return 0;
    }
  }

  /// مصاري طالعة من الصندوق.
  double get cashOut {
    switch (type) {
      case EntryType.pay:
        return amount;
      case EntryType.goods:
        return paidNow;
      case EntryType.collect:
      case EntryType.sale:
      case EntryType.production:
        return 0;
    }
  }

  /// المصروف (التكلفة) الذي تمثّله العملية.
  double get expense {
    switch (type) {
      case EntryType.goods:
        return amount;
      case EntryType.pay:
        return settles ? 0 : amount;
      case EntryType.collect:
      case EntryType.sale:
      case EntryType.production:
        return 0;
    }
  }

  /// نص قصير يصف العملية.
  String get title {
    switch (type) {
      case EntryType.production:
        return '${BlockProduct.byKey(product).title}: ${formatQty(pieces)} قطعة';
      case EntryType.sale:
        return (party ?? '').trim().isEmpty ? 'زبون نقدي' : party!.trim();
      case EntryType.pay:
      case EntryType.collect:
      case EntryType.goods:
        return (party ?? '').trim().isEmpty ? type.title : party!.trim();
    }
  }

  Entry copyWith({int? id, String? party}) {
    return Entry(
      id: id ?? this.id,
      type: type,
      party: party ?? this.party,
      category: category,
      product: product,
      amount: amount,
      currency: currency,
      quantity: quantity,
      unit: unit,
      unitPrice: unitPrice,
      unitCost: unitCost,
      truckCapacity: truckCapacity,
      tripFee: tripFee,
      trips: trips,
      transportPayer: transportPayer,
      paid: paid,
      settles: settles,
      details: details,
      voiceText: voiceText,
      at: at,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'type': type.key,
      'party': party,
      'category': category,
      'product': product,
      'amount': amount,
      'currency': currency,
      'quantity': quantity,
      'unit': unit,
      'unit_price': unitPrice,
      'unit_cost': unitCost,
      'truck_capacity': truckCapacity,
      'trip_fee': tripFee,
      'trips': trips,
      'transport_payer': transportPayer,
      'paid': paid,
      'settles': settles ? 1 : 0,
      'details': details,
      'voice_text': voiceText,
      'at': at.millisecondsSinceEpoch,
    };
  }

  static double? _d(Object? v) => v is num ? v.toDouble() : null;
  static int? _i(Object? v) => v is num ? v.toInt() : null;
  static String? _s(Object? v) => v is String ? v : null;

  static Entry fromMap(Map<String, Object?> m) {
    final Object? at = m['at'];
    return Entry(
      id: _i(m['id']),
      type: entryTypeOf(_s(m['type'])),
      party: _s(m['party']),
      category: _s(m['category']),
      product: _s(m['product']),
      amount: _d(m['amount']) ?? 0,
      currency: _s(m['currency']) ?? AppCurrency.syp,
      quantity: _d(m['quantity']),
      unit: _s(m['unit']),
      unitPrice: _d(m['unit_price']),
      unitCost: _d(m['unit_cost']),
      truckCapacity: _i(m['truck_capacity']),
      tripFee: _d(m['trip_fee']),
      trips: _i(m['trips']),
      transportPayer: _s(m['transport_payer']),
      paid: _d(m['paid']),
      settles: (_i(m['settles']) ?? 0) == 1,
      details: _s(m['details']),
      voiceText: _s(m['voice_text']),
      at: DateTime.fromMillisecondsSinceEpoch(at is num ? at.toInt() : 0),
    );
  }
}

/// حساب شخص: كل العمليات معه والرصيد.
class PartyAccount {
  PartyAccount(this.name);

  final String name;

  /// الرصيد حسب العملة: موجب = إلو علينا، سالب = عليه لنا.
  final Map<String, double> balance = <String, double>{};
  final Map<String, double> paidTo = <String, double>{};
  final Map<String, double> receivedFrom = <String, double>{};
  final Map<String, double> goodsFrom = <String, double>{};
  final Map<String, double> salesTo = <String, double>{};
  int count = 0;
  DateTime? lastAt;

  void add(Entry e) {
    count++;
    if (lastAt == null || e.at.isAfter(lastAt!)) lastAt = e.at;
    final double effect = e.balanceEffect;
    if (effect != 0) addAmount(balance, e.currency, effect);
    switch (e.type) {
      case EntryType.pay:
        addAmount(paidTo, e.currency, e.amount);
        break;
      case EntryType.collect:
        addAmount(receivedFrom, e.currency, e.amount);
        break;
      case EntryType.goods:
        addAmount(goodsFrom, e.currency, e.amount);
        break;
      case EntryType.sale:
        addAmount(salesTo, e.currency, e.saleTotal);
        break;
      case EntryType.production:
        break;
    }
  }

  bool get isSettled => isZeroMap(balance);

  /// إلو علينا (موجب).
  Map<String, double> get weOwe => <String, double>{
        for (final MapEntry<String, double> e in balance.entries)
          if (e.value > 0.005) e.key: e.value,
      };

  /// عليه لنا (قيمة موجبة).
  Map<String, double> get owesUs => <String, double>{
        for (final MapEntry<String, double> e in balance.entries)
          if (e.value < -0.005) e.key: -e.value,
      };
}

/// نص الرصيد: «إلو 500,000 ل.س» أو «عليه 2,000,000 ل.س» أو «مسدّد».
String balanceText(double v, String currency) {
  if (v > 0.005) return 'إلو ${formatMoney(v, currency)}';
  if (v < -0.005) return 'عليه ${formatMoney(-v, currency)}';
  return 'مسدّد';
}

Color balanceColor(double v) {
  if (v > 0.005) return AppColors.out;
  if (v < -0.005) return AppColors.inn;
  return AppColors.muted;
}
