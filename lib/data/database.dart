import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/payment.dart';
import '../utils/format.dart';

/// اسم محفوظ مع عدد دفعاته.
class NameEntry {
  const NameEntry({required this.id, required this.name, required this.count});

  final int id;
  final String name;
  final int count;
}

/// قاعدة البيانات المحلية (SQLite) - تعمل بالكامل بدون إنترنت.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    final Database? existing = _db;
    if (existing != null) return existing;
    final Database opened = await _open();
    _db = opened;
    return opened;
  }

  Future<Database> _open() async {
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, 'makbas_alsahn.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (Database d, int version) async {
        await d.execute('''
          CREATE TABLE payments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category TEXT NOT NULL,
            name TEXT NOT NULL,
            amount REAL NOT NULL,
            currency TEXT NOT NULL,
            details TEXT,
            paid_at INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await d.execute('CREATE INDEX idx_payments_paid_at ON payments(paid_at)');
        await d.execute('''
          CREATE TABLE names (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            norm TEXT NOT NULL UNIQUE
          )
        ''');
        await d.execute('''
          CREATE TABLE settings (
            k TEXT PRIMARY KEY,
            v TEXT
          )
        ''');
      },
    );
  }

  // ---------------------------------------------------------------- الإعدادات

  Future<String?> getSetting(String k) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows =
        await d.query('settings', where: 'k = ?', whereArgs: <Object?>[k], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  Future<void> setSetting(String k, String v) async {
    final Database d = await db;
    await d.insert(
      'settings',
      <String, Object?>{'k': k, 'v': v},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ------------------------------------------------------------------ الأسماء

  /// يرجع الاسم المعتمد: إن وُجد اسم مطابق (بعد التوحيد) يرجع المخزن، وإلا يحفظ الجديد.
  Future<String> _resolveName(DatabaseExecutor ex, String raw) async {
    final String clean = cleanName(raw);
    final String key = normalizeName(clean);
    final List<Map<String, Object?>> rows =
        await ex.query('names', where: 'norm = ?', whereArgs: <Object?>[key], limit: 1);
    if (rows.isNotEmpty) {
      return rows.first['name'] as String;
    }
    await ex.insert('names', <String, Object?>{'name': clean, 'norm': key});
    return clean;
  }

  Future<String> addName(String raw) async {
    final Database d = await db;
    return d.transaction<String>((Transaction txn) => _resolveName(txn, raw));
  }

  Future<List<NameEntry>> allNames() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.rawQuery(
      'SELECT n.id AS id, n.name AS name, '
      '(SELECT COUNT(*) FROM payments p WHERE p.name = n.name) AS cnt '
      'FROM names n ORDER BY n.norm',
    );
    return rows
        .map((Map<String, Object?> r) => NameEntry(
              id: r['id'] as int,
              name: r['name'] as String,
              count: (r['cnt'] as num).toInt(),
            ))
        .toList();
  }

  /// اقتراحات الأسماء: عند الحقل الفارغ تُرجع آخر الأسماء المستخدمة في هذا القسم.
  Future<List<String>> suggestNames(String query, String category, {int limit = 8}) async {
    final Database d = await db;
    final String q = normalizeName(query).replaceAll('%', '').replaceAll('_', '');
    if (q.isEmpty) {
      final List<Map<String, Object?>> rows = await d.rawQuery(
        'SELECT name FROM payments WHERE category = ? '
        'GROUP BY name ORDER BY MAX(paid_at) DESC LIMIT ?',
        <Object?>[category, limit],
      );
      return rows.map((Map<String, Object?> r) => r['name'] as String).toList();
    }
    final List<Map<String, Object?>> rows = await d.rawQuery(
      'SELECT n.name AS name, '
      '(SELECT COUNT(*) FROM payments p WHERE p.name = n.name AND p.category = ?) AS c '
      'FROM names n WHERE n.norm LIKE ? '
      'ORDER BY (CASE WHEN n.norm LIKE ? THEN 0 ELSE 1 END), c DESC, n.name LIMIT ?',
      <Object?>[category, '%$q%', '$q%', limit],
    );
    return rows.map((Map<String, Object?> r) => r['name'] as String).toList();
  }

  /// إعادة تسمية اسم (وتحديث كل دفعاته). إن كان الاسم الجديد موجوداً يتم الدمج.
  Future<bool> renameName(int id, String newNameRaw) async {
    final String newName = cleanName(newNameRaw);
    if (newName.isEmpty) return false;
    final Database d = await db;
    await d.transaction<void>((Transaction txn) async {
      final List<Map<String, Object?>> cur =
          await txn.query('names', where: 'id = ?', whereArgs: <Object?>[id], limit: 1);
      if (cur.isEmpty) return;
      final String oldName = cur.first['name'] as String;
      final String key = normalizeName(newName);
      final List<Map<String, Object?>> clash = await txn.query(
        'names',
        where: 'norm = ? AND id <> ?',
        whereArgs: <Object?>[key, id],
        limit: 1,
      );
      if (clash.isNotEmpty) {
        final String targetName = clash.first['name'] as String;
        await txn.update(
          'payments',
          <String, Object?>{'name': targetName},
          where: 'name = ?',
          whereArgs: <Object?>[oldName],
        );
        await txn.delete('names', where: 'id = ?', whereArgs: <Object?>[id]);
      } else {
        await txn.update(
          'names',
          <String, Object?>{'name': newName, 'norm': key},
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        await txn.update(
          'payments',
          <String, Object?>{'name': newName},
          where: 'name = ?',
          whereArgs: <Object?>[oldName],
        );
      }
    });
    return true;
  }

  /// حذف الاسم من قائمة الأسماء فقط (دفعاته القديمة تبقى في السجل).
  Future<void> deleteName(int id) async {
    final Database d = await db;
    await d.delete('names', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ------------------------------------------------------------------ الدفعات

  Future<int> insertPayment(Payment pay) async {
    final Database d = await db;
    return d.transaction<int>((Transaction txn) async {
      final String name = await _resolveName(txn, pay.name);
      final Map<String, Object?> map = pay.toMap();
      map.remove('id');
      map['name'] = name;
      map['created_at'] = DateTime.now().millisecondsSinceEpoch;
      return txn.insert('payments', map);
    });
  }

  Future<void> updatePayment(Payment pay) async {
    final int? id = pay.id;
    if (id == null) return;
    final Database d = await db;
    await d.transaction<void>((Transaction txn) async {
      final String name = await _resolveName(txn, pay.name);
      final Map<String, Object?> map = pay.toMap();
      map.remove('id');
      map['name'] = name;
      await txn.update('payments', map, where: 'id = ?', whereArgs: <Object?>[id]);
    });
  }

  Future<void> deletePayment(int id) async {
    final Database d = await db;
    await d.delete('payments', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// الدفعات بين تاريخين (من وإلى - الأخير غير شامل)، الأحدث أولاً.
  Future<List<Payment>> paymentsBetween(DateTime from, DateTime toExclusive) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'payments',
      where: 'paid_at >= ? AND paid_at < ?',
      whereArgs: <Object?>[from.millisecondsSinceEpoch, toExclusive.millisecondsSinceEpoch],
      orderBy: 'paid_at DESC, id DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<Payment>> recentPayments(int limit) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'payments',
      orderBy: 'paid_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(Payment.fromMap).toList();
  }

  // ------------------------------------------------------ النسخ الاحتياطي

  Future<Map<String, Object?>> exportAll() async {
    final Database d = await db;
    final List<Map<String, Object?>> pays = await d.query('payments', orderBy: 'id');
    final List<Map<String, Object?>> names = await d.query('names', orderBy: 'id');
    final List<Map<String, Object?>> settings = await d.query('settings');
    final Map<String, Object?> settingsMap = <String, Object?>{};
    for (final Map<String, Object?> r in settings) {
      settingsMap[r['k'] as String] = r['v'];
    }
    return <String, Object?>{
      'app': 'makbas_alsahn',
      'format': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'payments': pays
          .map((Map<String, Object?> r) => <String, Object?>{
                'category': r['category'],
                'name': r['name'],
                'amount': r['amount'],
                'currency': r['currency'],
                'details': r['details'],
                'paid_at': r['paid_at'],
                'created_at': r['created_at'],
              })
          .toList(),
      'names': names.map((Map<String, Object?> r) => r['name']).toList(),
      'settings': settingsMap,
    };
  }

  /// يستبدل كل البيانات الحالية بمحتوى النسخة الاحتياطية. يرجع عدد الدفعات المستعادة.
  Future<int> importAll(Map<String, dynamic> data) async {
    if (data['app'] != 'makbas_alsahn') {
      throw const FormatException('هذا الملف ليس نسخة احتياطية لتطبيق مكبس الصحن');
    }
    final dynamic pays = data['payments'];
    if (pays is! List) {
      throw const FormatException('ملف النسخة الاحتياطية تالف');
    }
    final Database d = await db;
    int count = 0;
    await d.transaction<void>((Transaction txn) async {
      await txn.delete('payments');
      await txn.delete('names');
      await txn.delete('settings');

      final Batch batch = txn.batch();

      // الاسم المعتمد لكل صيغة موحّدة (حتى لا تتكرر "أحمد" و"احمد" كاسمين).
      final Map<String, String> canon = <String, String>{};

      final dynamic nameList = data['names'];
      if (nameList is List) {
        for (final dynamic n in nameList) {
          if (n is String) {
            final String clean = cleanName(n);
            if (clean.isNotEmpty) {
              canon.putIfAbsent(normalizeName(clean), () => clean);
            }
          }
        }
      }

      for (final dynamic item in pays) {
        if (item is! Map) continue;
        final dynamic category = item['category'];
        final dynamic name = item['name'];
        final dynamic amount = item['amount'];
        final dynamic paidAt = item['paid_at'];
        if (category is! String || name is! String || amount is! num || paidAt is! int) {
          continue;
        }
        final String clean = cleanName(name);
        if (clean.isEmpty) continue;
        final String stored = canon.putIfAbsent(normalizeName(clean), () => clean);
        final dynamic currency = item['currency'];
        final dynamic details = item['details'];
        final dynamic createdAt = item['created_at'];
        batch.insert('payments', <String, Object?>{
          'category': category,
          'name': stored,
          'amount': amount.toDouble(),
          'currency': currency is String && AppCurrency.all.contains(currency)
              ? currency
              : AppCurrency.syp,
          'details': details is String ? details : null,
          'paid_at': paidAt,
          'created_at': createdAt is int ? createdAt : paidAt,
        });
        count++;
      }

      canon.forEach((String norm, String name) {
        batch.insert('names', <String, Object?>{'name': name, 'norm': norm});
      });

      final dynamic settings = data['settings'];
      if (settings is Map) {
        final dynamic cur = settings['currency'];
        if (cur is String && AppCurrency.all.contains(cur)) {
          batch.insert(
            'settings',
            <String, Object?>{'k': 'currency', 'v': cur},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      await batch.commit(noResult: true);
    });
    return count;
  }
}
