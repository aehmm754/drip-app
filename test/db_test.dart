import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:makbas_alsahn/core/format.dart';
import 'package:makbas_alsahn/data/database.dart';
import 'package:makbas_alsahn/data/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final AppDatabase db = AppDatabase.instance;
  final DateTime d = DateTime(2026, 12, 10, 9);

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final String dir = await getDatabasesPath();
    final File f = File('$dir/makbas_alsahn.db');
    if (f.existsSync()) f.deleteSync();
  });

  test('إضافة عمليات وتوحيد الأسماء', () async {
    await db.insertEntry(Entry(type: EntryType.pay, party: 'أبو خالد', amount: 1000, currency: AppCurrency.syp, at: d));
    await db.insertEntry(Entry(type: EntryType.pay, party: 'ابو  خالد', amount: 2000, currency: AppCurrency.syp, at: d));
    final List<String> names = await db.partyNames();
    expect(names.length, 1);
    final List<Entry> list = await db.partyEntries('أبو خالد');
    expect(list.length, 2);
  });

  test('اقتراح الأسماء', () async {
    await db.insertEntry(Entry(type: EntryType.sale, party: 'أبو محمود', product: 'b12', quantity: 10, unitPrice: 2600, currency: AppCurrency.syp, at: d));
    final List<String> s = await db.suggestParties('ابو');
    expect(s.toSet(), <String>{'أبو خالد', 'أبو محمود'});
    final List<String> recent = await db.suggestParties('', type: EntryType.sale);
    expect(recent.first, 'أبو محمود');
  });

  test('تعديل الاسم مع دمج الحسابات', () async {
    await db.insertEntry(Entry(type: EntryType.collect, party: 'خالد', amount: 500, currency: AppCurrency.syp, at: d));
    await db.renameParty('خالد', 'أبو خالد');
    final List<Entry> list = await db.partyEntries('أبو خالد');
    expect(list.length, 3);
    expect((await db.partyNames()).contains('خالد'), isFalse);
  });

  test('النسخ الاحتياطي: تصدير ثم استعادة', () async {
    final Map<String, Object?> data = await db.exportAll();
    final int before = (await db.allEntries()).length;
    final int n = await db.importAll(Map<String, dynamic>.from(data));
    expect(n, before);
    expect((await db.allEntries()).length, before);
  });

  test('استعادة نسخة من التطبيق القديم (الصيغة 2)', () async {
    final int at = d.millisecondsSinceEpoch;
    final Map<String, dynamic> legacy = <String, dynamic>{
      'app': 'makbas_alsahn',
      'format': 2,
      'payments': <Map<String, dynamic>>[
        <String, dynamic>{'category': 'gravel', 'name': 'أبو خالد', 'amount': 1500000, 'currency': 'SYP', 'details': 'نقلة بحص', 'paid_at': at, 'created_at': at},
        <String, dynamic>{'category': 'labor', 'name': 'أحمد', 'amount': 250000, 'currency': 'SYP', 'details': null, 'paid_at': at, 'created_at': at},
      ],
      'names': <String>['أبو خالد', 'أحمد', 'سامر'],
      'settings': <String, dynamic>{'currency': 'USD'},
      'sales': <Map<String, dynamic>>[
        <String, dynamic>{'product': 'b15', 'customer': 'المهندس سامي', 'pieces': 800, 'unit_cost': 2500, 'unit_price': 3100, 'truck_capacity': 500, 'trip_fee': 150000, 'trips': 2, 'transport_payer': 'customer', 'currency': 'SYP', 'notes': null, 'sold_at': at, 'created_at': at},
      ],
      'production': <Map<String, dynamic>>[
        <String, dynamic>{'product': 'b12', 'quantity': 900, 'notes': null, 'produced_at': at, 'created_at': at},
      ],
    };
    final int n = await db.importAll(legacy);
    expect(n, 4);
    final List<Entry> all = await db.allEntries();
    final Entry sale = all.firstWhere((Entry e) => e.type == EntryType.sale);
    expect(sale.saleTotal, 800 * 3100 + 300000);
    expect(sale.remaining, 0);
    expect(all.where((Entry e) => e.type == EntryType.pay).every((Entry e) => !e.settles), isTrue);
    expect((await db.partyNames()).toSet(), <String>{'أبو خالد', 'أحمد', 'سامر', 'المهندس سامي'});
    expect(await db.getSetting('currency'), 'USD');
  });

  test('رفض ملف ليس نسخة احتياطية', () async {
    await expectLater(db.importAll(<String, dynamic>{'app': 'other'}), throwsFormatException);
  });
}
