import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../utils/format.dart';

/// حالة التطبيق العامة: العملة الافتراضية + عدّاد تغيّر البيانات لتحديث الشاشات.
class AppController extends ChangeNotifier {
  AppController(this.database);

  final AppDatabase database;

  String _currency = AppCurrency.syp;
  int _revision = 0;

  String get currency => _currency;

  /// يزيد كلما تغيّرت البيانات (إضافة/تعديل/حذف/استعادة) لتعيد الشاشات تحميل نفسها.
  int get revision => _revision;

  Future<void> init() async {
    await _loadCurrency();
  }

  Future<void> _loadCurrency() async {
    final String? saved = await database.getSetting('currency');
    if (saved != null && AppCurrency.all.contains(saved)) {
      _currency = saved;
    }
  }

  Future<void> setCurrency(String code) async {
    if (!AppCurrency.all.contains(code)) return;
    _currency = code;
    await database.setSetting('currency', code);
    notifyListeners();
  }

  /// تُستدعى بعد أي تغيير في الدفعات أو الأسماء.
  void dataChanged() {
    _revision++;
    notifyListeners();
  }

  /// بعد استعادة نسخة احتياطية.
  Future<void> reloadFromDatabase() async {
    await _loadCurrency();
    dataChanged();
  }
}

/// يوفّر AppController لكل الشاشات.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope غير موجود في الشجرة');
    return scope!.notifier!;
  }
}
