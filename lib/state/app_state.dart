import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../data/database.dart';
import '../data/models.dart';

/// القيم الافتراضية لبيع نوع بلوك (تنحفظ من آخر بيعة أو من الإعدادات).
class SaleDefaults {
  const SaleDefaults({this.cost, this.price, this.capacity, this.tripFee, this.payer = TransportPayer.plant});

  final double? cost;
  final double? price;
  final int? capacity;
  final double? tripFee;
  final String payer;
}

/// حالة التطبيق: العملة الافتراضية، لغة التعرف على الصوت، ورقم تحديث البيانات.
class AppController extends ChangeNotifier {
  AppController(this.database);

  final AppDatabase database;

  String _currency = AppCurrency.syp;
  String? _speechLocale;
  int _revision = 0;

  String get currency => _currency;
  String? get speechLocale => _speechLocale;

  /// يزيد مع كل تعديل على البيانات حتى تعيد الشاشات التحميل.
  int get revision => _revision;

  Future<void> init() async {
    final String? cur = await database.getSetting('currency');
    if (cur != null && AppCurrency.all.contains(cur)) _currency = cur;
    _speechLocale = await database.getSetting('speech_locale');
  }

  Future<void> setCurrency(String code) async {
    if (!AppCurrency.all.contains(code)) return;
    _currency = code;
    await database.setSetting('currency', code);
    notifyListeners();
  }

  Future<void> setSpeechLocale(String? id) async {
    _speechLocale = id;
    await database.setSetting('speech_locale', id);
    notifyListeners();
  }

  void dataChanged() {
    _revision++;
    notifyListeners();
  }

  Future<void> reloadFromDatabase() async {
    await init();
    dataChanged();
  }

  Future<SaleDefaults> saleDefaults(String product) async {
    final double? cost = await database.getDouble('sale_cost_$product');
    final double? price = await database.getDouble('sale_price_$product');
    final double? cap = await database.getDouble('sale_truck_$product');
    final double? fee = await database.getDouble('sale_trip_fee');
    final String? payer = await database.getSetting('sale_payer');
    return SaleDefaults(
      cost: cost,
      price: price,
      capacity: cap?.round(),
      tripFee: fee,
      payer: payer == TransportPayer.customer ? TransportPayer.customer : TransportPayer.plant,
    );
  }

  Future<void> saveSaleDefaults(Entry s) async {
    final String p = s.product ?? BlockProduct.b12.key;
    if ((s.unitCost ?? 0) > 0) await database.setSetting('sale_cost_$p', s.unitCost.toString());
    if ((s.unitPrice ?? 0) > 0) await database.setSetting('sale_price_$p', s.unitPrice.toString());
    if ((s.truckCapacity ?? 0) > 0) await database.setSetting('sale_truck_$p', s.truckCapacity.toString());
    if ((s.tripFee ?? 0) > 0) await database.setSetting('sale_trip_fee', s.tripFee.toString());
    if (s.transportPayer != null) await database.setSetting('sale_payer', s.transportPayer);
  }
}

/// يوفّر [AppController] لكل الشاشات.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child})
      : super(notifier: controller);

  static AppController of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope غير موجود');
    return scope!.notifier!;
  }

  /// بدون الاشتراك في التحديثات (للاستخدام داخل الدوال).
  static AppController read(BuildContext context) {
    final AppScope? scope = context.getInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }
}
