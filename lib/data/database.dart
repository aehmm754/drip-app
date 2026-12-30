import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/arabic.dart';
import '../core/format.dart';
import 'models.dart';

/// اسم محفوظ في قائمة الأسماء.
class PartyRow {
  const PartyRow({required this.name, this.phone, this.count = 0, this.lastAt});

  final String name;
  final String? phone;
  final int count;
  final DateTime? lastAt;
}

/// قاعدة البيانات المحلية (SQLite) - تعمل بدون إنترنت.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const int _version = 3;
  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, 'makbas_alsahn.db');
    return openDatabase(
      path,
      version: _version,
      onCreate: (Database d, int version) async {
        await _createSchema(d);
      },
      onUpgrade: (Database d, int oldVersion, int newVersion) async {
        if (oldVersion < 3) {
          await _createSchema(d);
          await _migrateLegacy(d);
        }
      },
    );
  }

  static Future<void> _createSchema(DatabaseExecutor d) async {
    await d.execute('''
      CREATE TABLE IF NOT EXISTS entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        party TEXT,
        category TEXT,
        product TEXT,
        amount REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL,
        quantity REAL,
        unit TEXT,
        unit_price REAL,
        unit_cost REAL,
        truck_capacity INTEGER,
        trip_fee REAL,
        trips INTEGER,
        transport_payer TEXT,
        paid REAL,
        settles INTEGER NOT NULL DEFAULT 0,
        details TEXT,
        voice_text TEXT,
        at INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await d.execute('CREATE INDEX IF NOT EXISTS idx_entries_at ON entries(at)');
    await d.execute('CREATE INDEX IF NOT EXISTS idx_entries_party ON entries(party)');
    await d.execute('''
      CREATE TABLE IF NOT EXISTS parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        norm TEXT NOT NULL UNIQUE,
        phone TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await d.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        k TEXT PRIMARY KEY,
        v TEXT
      )
    ''');
  }

  static Future<bool> _hasTable(DatabaseExecutor d, String name) async {
    final List<Map<String, Object?>> r = await d.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      <Object?>[name],
    );
    return r.isNotEmpty;
  }

  /// ترحيل جداول الإصدارات القديمة (دفعات، مبيعات، إنتاج، أسماء) إلى السجل الموحّد.
  static Future<void> _migrateLegacy(DatabaseExecutor d) async {
    final Map<String, Object?> legacy = <String, Object?>{'app': 'makbas_alsahn', 'format': 2};
    if (await _hasTable(d, 'payments')) {
      legacy['payments'] = await d.query('payments', orderBy: 'id');
    }
    if (await _hasTable(d, 'sales')) {
      legacy['sales'] = await d.query('sales', orderBy: 'id');
    }
    if (await _hasTable(d, 'production')) {
      legacy['production'] = await d.query('production', orderBy: 'id');
    }
    if (await _hasTable(d, 'names')) {
      final List<Map<String, Object?>> names = await d.query('names', orderBy: 'id');
      legacy['names'] = names.map((Map<String, Object?> r) => r['name']).toList();
    }
    final LegacyConversion conv = convertBackup(legacy);
    final int now = DateTime.now().millisecondsSinceEpoch;
    for (final Entry e in conv.entries) {
      final Map<String, Object?> map = e.toMap()..remove('id');
      map['created_at'] = now;
      await d.insert('entries', map);
    }
    for (final String n in conv.parties) {
      await d.insert(
        'parties',
        <String, Object?>{'name': n, 'norm': normalizeName(n), 'created_at': now},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    for (final String t in <String>['payments', 'sales', 'production', 'names']) {
      await d.execute('DROP TABLE IF EXISTS $t');
    }
  }

  // ---------------------------------------------------------------- الإعدادات

  Future<String?> getSetting(String key) async {
    final Database d = await db;
    final List<Map<String, Object?>> r =
        await d.query('settings', where: 'k = ?', whereArgs: <Object?>[key], limit: 1);
    if (r.isEmpty) return null;
    return r.first['v'] as String?;
  }

  Future<double?> getDouble(String key) async {
    final String? v = await getSetting(key);
    return v == null ? null : double.tryParse(v);
  }

  Future<void> setSetting(String key, String? value) async {
    final Database d = await db;
    if (value == null) {
      await d.delete('settings', where: 'k = ?', whereArgs: <Object?>[key]);
      return;
    }
    await d.insert(
      'settings',
      <String, Object?>{'k': key, 'v': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------- الأسماء

  /// يعيد الاسم المحفوظ المطابق (حتى لا تتكرر "أحمد" و"احمد")، ويضيفه إذا كان جديداً.
  static Future<String> _resolveParty(DatabaseExecutor d, String raw) async {
    final String clean = cleanName(raw);
    if (clean.isEmpty) return clean;
    final String norm = normalizeName(clean);
    final List<Map<String, Object?>> r =
        await d.query('parties', where: 'norm = ?', whereArgs: <Object?>[norm], limit: 1);
    if (r.isNotEmpty) return r.first['name'] as String;
    await d.insert(
      'parties',
      <String, Object?>{'name': clean, 'norm': norm, 'created_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return clean;
  }

  Future<String> addParty(String raw) async {
    final Database d = await db;
    return _resolveParty(d, raw);
  }

  /// كل الأسماء مع عدد عملياتها وآخر عملية.
  Future<List<PartyRow>> allParties() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.rawQuery(
      'SELECT p.name AS name, p.phone AS phone, '
      '(SELECT COUNT(*) FROM entries e WHERE e.party = p.name) AS cnt, '
      '(SELECT MAX(at) FROM entries e WHERE e.party = p.name) AS last '
      'FROM parties p',
    );
    final List<PartyRow> list = rows.map((Map<String, Object?> r) {
      final Object? last = r['last'];
      return PartyRow(
        name: r['name'] as String,
        phone: r['phone'] as String?,
        count: ((r['cnt'] as num?) ?? 0).toInt(),
        lastAt: last is num ? DateTime.fromMillisecondsSinceEpoch(last.toInt()) : null,
      );
    }).toList();
    list.sort((PartyRow a, PartyRow b) {
      final int la = a.lastAt?.millisecondsSinceEpoch ?? 0;
      final int lb = b.lastAt?.millisecondsSinceEpoch ?? 0;
      return lb.compareTo(la);
    });
    return list;
  }

  /// اقتراحات أسماء: عند الحقل الفارغ آخر الأسماء المستعملة (لنفس نوع العملية أولاً).
  Future<List<String>> suggestParties(String query, {EntryType? type, int limit = 8}) async {
    final Database d = await db;
    final String q = normalizeName(query).replaceAll('%', '').replaceAll('_', '');
    if (q.isEmpty) {
      final List<Map<String, Object?>> rows = await d.rawQuery(
        'SELECT party, MAX(CASE WHEN type = ? THEN at + 100000000000000 ELSE at END) AS score '
        'FROM entries WHERE party IS NOT NULL AND length(party) > 0 '
        'GROUP BY party ORDER BY score DESC LIMIT ?',
        <Object?>[type?.key ?? '', limit],
      );
      return rows.map((Map<String, Object?> r) => r['party'] as String).toList();
    }
    final List<Map<String, Object?>> rows = await d.rawQuery(
      'SELECT p.name AS name, (SELECT COUNT(*) FROM entries e WHERE e.party = p.name) AS c '
      'FROM parties p WHERE p.norm LIKE ? '
      'ORDER BY (CASE WHEN p.norm LIKE ? THEN 0 ELSE 1 END), c DESC, p.name LIMIT ?',
      <Object?>['%$q%', '$q%', limit],
    );
    return rows.map((Map<String, Object?> r) => r['name'] as String).toList();
  }

  /// كل الأسماء (لفهم الجمل الصوتية).
  Future<List<String>> partyNames() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query('parties', columns: <String>['name']);
    return rows.map((Map<String, Object?> r) => r['name'] as String).toList();
  }

  /// تعديل اسم (إذا كان الاسم الجديد موجوداً يُدمج الحسابان).
  Future<void> renameParty(String oldName, String newRaw) async {
    final String newName = cleanName(newRaw);
    if (newName.isEmpty || newName == oldName) return;
    final Database d = await db;
    await d.transaction<void>((Transaction txn) async {
      final String norm = normalizeName(newName);
      final List<Map<String, Object?>> existing =
          await txn.query('parties', where: 'norm = ?', whereArgs: <Object?>[norm], limit: 1);
      if (existing.isNotEmpty && existing.first['name'] != oldName) {
        final String target = existing.first['name'] as String;
        await txn.update('entries', <String, Object?>{'party': target},
            where: 'party = ?', whereArgs: <Object?>[oldName]);
        await txn.delete('parties', where: 'name = ?', whereArgs: <Object?>[oldName]);
      } else {
        await txn.update('parties', <String, Object?>{'name': newName, 'norm': norm},
            where: 'name = ?', whereArgs: <Object?>[oldName]);
        await txn.update('entries', <String, Object?>{'party': newName},
            where: 'party = ?', whereArgs: <Object?>[oldName]);
      }
    });
  }

  Future<void> setPartyPhone(String name, String? phone) async {
    final Database d = await db;
    await d.update('parties', <String, Object?>{'phone': phone},
        where: 'name = ?', whereArgs: <Object?>[name]);
  }

  /// حذف اسم من القائمة (لا يحذف العمليات).
  Future<void> deleteParty(String name) async {
    final Database d = await db;
    await d.delete('parties', where: 'name = ?', whereArgs: <Object?>[name]);
  }

  // ---------------------------------------------------------------- العمليات

  Future<int> insertEntry(Entry e) async {
    final Database d = await db;
    return d.transaction<int>((Transaction txn) async {
      final Map<String, Object?> map = e.toMap()..remove('id');
      final String party = cleanName(e.party ?? '');
      map['party'] = party.isEmpty ? null : await _resolveParty(txn, party);
      map['created_at'] = DateTime.now().millisecondsSinceEpoch;
      return txn.insert('entries', map);
    });
  }

  Future<void> updateEntry(Entry e) async {
    final int? id = e.id;
    if (id == null) return;
    final Database d = await db;
    await d.transaction<void>((Transaction txn) async {
      final Map<String, Object?> map = e.toMap()..remove('id');
      final String party = cleanName(e.party ?? '');
      map['party'] = party.isEmpty ? null : await _resolveParty(txn, party);
      await txn.update('entries', map, where: 'id = ?', whereArgs: <Object?>[id]);
    });
  }

  Future<void> deleteEntry(int id) async {
    final Database d = await db;
    await d.delete('entries', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<Entry?> entryById(int id) async {
    final Database d = await db;
    final List<Map<String, Object?>> r =
        await d.query('entries', where: 'id = ?', whereArgs: <Object?>[id], limit: 1);
    return r.isEmpty ? null : Entry.fromMap(r.first);
  }

  /// العمليات بين تاريخين (الأخير غير شامل)، الأحدث أولاً.
  Future<List<Entry>> entriesBetween(DateTime from, DateTime toExclusive) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'entries',
      where: 'at >= ? AND at < ?',
      whereArgs: <Object?>[from.millisecondsSinceEpoch, toExclusive.millisecondsSinceEpoch],
      orderBy: 'at DESC, id DESC',
    );
    return rows.map(Entry.fromMap).toList();
  }

  Future<List<Entry>> allEntries() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query('entries', orderBy: 'at DESC, id DESC');
    return rows.map(Entry.fromMap).toList();
  }

  Future<List<Entry>> recentEntries(int limit) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows =
        await d.query('entries', orderBy: 'at DESC, id DESC', limit: limit);
    return rows.map(Entry.fromMap).toList();
  }

  Future<List<Entry>> partyEntries(String name) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'entries',
      where: 'party = ?',
      whereArgs: <Object?>[name],
      orderBy: 'at DESC, id DESC',
    );
    return rows.map(Entry.fromMap).toList();
  }

  // ------------------------------------------------------- النسخ الاحتياطي

  Future<Map<String, Object?>> exportAll() async {
    final Database d = await db;
    final List<Map<String, Object?>> entries = await d.query('entries', orderBy: 'id');
    final List<Map<String, Object?>> parties = await d.query('parties', orderBy: 'id');
    final List<Map<String, Object?>> settings = await d.query('settings');
    return <String, Object?>{
      'app': 'makbas_alsahn',
      'format': 3,
      'exported_at': DateTime.now().toIso8601String(),
      'entries': entries.map((Map<String, Object?> r) => Map<String, Object?>.from(r)..remove('id')).toList(),
      'parties': parties
          .map((Map<String, Object?> r) => <String, Object?>{'name': r['name'], 'phone': r['phone']})
          .toList(),
      'settings': <String, Object?>{
        for (final Map<String, Object?> r in settings) r['k'] as String: r['v'],
      },
    };
  }

  /// استعادة نسخة احتياطية (يستبدل كل البيانات). يقبل نسخ التطبيق القديمة أيضاً.
  /// يعيد عدد العمليات المستعادة.
  Future<int> importAll(Map<String, dynamic> data) async {
    if (data['app'] != 'makbas_alsahn') {
      throw const FormatException('هذا الملف ليس نسخة احتياطية من تطبيق مكبس الصحن');
    }
    final LegacyConversion conv = convertBackup(data);
    final Database d = await db;
    await d.transaction<void>((Transaction txn) async {
      await txn.delete('entries');
      await txn.delete('parties');
      await txn.delete('settings');
      final Batch batch = txn.batch();
      final int now = DateTime.now().millisecondsSinceEpoch;
      final Map<String, String> canon = <String, String>{};
      for (final String n in conv.parties) {
        canon.putIfAbsent(normalizeName(n), () => n);
      }
      for (final Entry e in conv.entries) {
        final Map<String, Object?> map = e.toMap()..remove('id');
        final String party = cleanName(e.party ?? '');
        if (party.isNotEmpty) {
          map['party'] = canon.putIfAbsent(normalizeName(party), () => party);
        }
        map['created_at'] = now;
        batch.insert('entries', map);
      }
      canon.forEach((String norm, String name) {
        batch.insert('parties', <String, Object?>{
          'name': name,
          'norm': norm,
          'phone': conv.phones[norm],
          'created_at': now,
        });
      });
      conv.settings.forEach((String k, String v) {
        batch.insert('settings', <String, Object?>{'k': k, 'v': v});
      });
      await batch.commit(noResult: true);
    });
    return conv.entries.length;
  }
}

/// نتيجة قراءة ملف نسخة احتياطية (جديد أو قديم).
class LegacyConversion {
  final List<Entry> entries = <Entry>[];
  final List<String> parties = <String>[];
  final Map<String, String?> phones = <String, String?>{};
  final Map<String, String> settings = <String, String>{};
}

double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
String? _str(Object? v) => v is String ? v : null;

/// يحوّل أي نسخة احتياطية (الإصدارات 1 و2 القديمة، أو 3 الجديدة) إلى عمليات السجل الموحّد.
LegacyConversion convertBackup(Map<dynamic, dynamic> data) {
  final LegacyConversion out = LegacyConversion();
  final int format = _int(data['format']) ?? 1;

  // الإعدادات
  final Object? settings = data['settings'];
  if (settings is Map) {
    settings.forEach((dynamic k, dynamic v) {
      if (k is String && v != null) out.settings[k] = v.toString();
    });
  }

  if (format >= 3) {
    final Object? list = data['entries'];
    if (list is List) {
      for (final Object? item in list) {
        if (item is! Map) continue;
        try {
          out.entries.add(Entry.fromMap(Map<String, Object?>.from(item)));
        } catch (_) {
          // تجاهل السجل التالف
        }
      }
    }
    final Object? ps = data['parties'];
    if (ps is List) {
      for (final Object? item in ps) {
        if (item is Map) {
          final String? n = _str(item['name']);
          if (n != null && cleanName(n).isNotEmpty) {
            out.parties.add(cleanName(n));
            out.phones[normalizeName(n)] = _str(item['phone']);
          }
        } else if (item is String && cleanName(item).isNotEmpty) {
          out.parties.add(cleanName(item));
        }
      }
    }
    return out;
  }

  // ---- الصيغ القديمة (1 و 2)
  final Object? names = data['names'];
  if (names is List) {
    for (final Object? n in names) {
      if (n is String && cleanName(n).isNotEmpty) out.parties.add(cleanName(n));
    }
  }

  final Object? pays = data['payments'];
  if (pays is List) {
    for (final Object? item in pays) {
      if (item is! Map) continue;
      final String? name = _str(item['name']);
      final double? amount = _num(item['amount']);
      final int? at = _int(item['paid_at']);
      if (name == null || amount == null || at == null) continue;
      out.entries.add(Entry(
        type: EntryType.pay,
        party: cleanName(name),
        category: _str(item['category']) ?? ExpenseCategory.other.key,
        amount: amount,
        currency: _validCurrency(_str(item['currency'])),
        details: _str(item['details']),
        settles: false,
        at: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }
  }

  final Object? sales = data['sales'];
  if (sales is List) {
    for (final Object? item in sales) {
      if (item is! Map) continue;
      final String? customer = _str(item['customer']);
      final double? pieces = _num(item['pieces']);
      final double? price = _num(item['unit_price']);
      final int? at = _int(item['sold_at']);
      if (customer == null || pieces == null || price == null || at == null) continue;
      final int trips = _int(item['trips']) ?? 0;
      final double fee = _num(item['trip_fee']) ?? 0;
      final String payer = _str(item['transport_payer']) ?? TransportPayer.plant;
      final Entry draft = Entry(
        type: EntryType.sale,
        party: cleanName(customer),
        product: _str(item['product']) ?? BlockProduct.b12.key,
        currency: _validCurrency(_str(item['currency'])),
        quantity: pieces,
        unitPrice: price,
        unitCost: _num(item['unit_cost']) ?? 0,
        truckCapacity: _int(item['truck_capacity']),
        tripFee: fee,
        trips: trips,
        transportPayer: payer,
        details: _str(item['notes']),
        at: DateTime.fromMillisecondsSinceEpoch(at),
      );
      // في الإصدار القديم كانت كل بيعة مقبوضة بالكامل.
      out.entries.add(Entry(
        type: EntryType.sale,
        party: draft.party,
        product: draft.product,
        amount: draft.saleTotal,
        currency: draft.currency,
        quantity: draft.quantity,
        unitPrice: draft.unitPrice,
        unitCost: draft.unitCost,
        truckCapacity: draft.truckCapacity,
        tripFee: draft.tripFee,
        trips: draft.trips,
        transportPayer: draft.transportPayer,
        paid: draft.saleTotal,
        details: draft.details,
        at: draft.at,
      ));
      out.parties.add(cleanName(customer));
    }
  }

  final Object? prod = data['production'];
  if (prod is List) {
    for (final Object? item in prod) {
      if (item is! Map) continue;
      final double? q = _num(item['quantity']);
      final int? at = _int(item['produced_at']);
      if (q == null || at == null) continue;
      out.entries.add(Entry(
        type: EntryType.production,
        product: _str(item['product']) ?? BlockProduct.b12.key,
        quantity: q,
        currency: AppCurrency.syp,
        details: _str(item['notes']),
        at: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }
  }

  for (final Entry e in out.entries) {
    final String n = cleanName(e.party ?? '');
    if (n.isNotEmpty) out.parties.add(n);
  }
  return out;
}

String _validCurrency(String? c) => AppCurrency.all.contains(c) ? c! : AppCurrency.syp;

/// هل يطابق الاسم نص البحث؟ (يستخدم في البحث داخل التطبيق)
bool partyMatches(String name, String query) => arContains(name, query);
