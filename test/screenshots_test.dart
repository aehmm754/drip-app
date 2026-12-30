// يولّد لقطات شاشة وملفات PDF تجريبية للمراجعة (يُشغَّل في GitHub Actions).
// التشغيل: flutter test test/screenshots_test.dart
@Tags(<String>['screenshots'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makbas_alsahn/app.dart';
import 'package:makbas_alsahn/core/format.dart';
import 'package:makbas_alsahn/data/database.dart';
import 'package:makbas_alsahn/data/ledger.dart';
import 'package:makbas_alsahn/data/models.dart';
import 'package:makbas_alsahn/export/reports.dart';
import 'package:makbas_alsahn/export/texts.dart';
import 'package:makbas_alsahn/state/app_state.dart';
import 'package:makbas_alsahn/theme.dart';
import 'package:makbas_alsahn/ui/accounts_screen.dart';
import 'package:makbas_alsahn/ui/entry_form.dart';
import 'package:makbas_alsahn/ui/ledger_screen.dart';
import 'package:makbas_alsahn/ui/party_screen.dart';
import 'package:makbas_alsahn/ui/settings_screen.dart';
import 'package:makbas_alsahn/ui/voice_sheet.dart';
import 'package:makbas_alsahn/voice/command_parser.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String outDir = 'ci_logs/shots';

Future<void> _loadFonts() async {
  final FontLoader cairo = FontLoader('Cairo')
    ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Cairo-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
  await cairo.load();
  final String? root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final File icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final Uint8List bytes = icons.readAsBytesSync();
      final FontLoader loader = FontLoader('MaterialIcons')..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  }
}

Future<void> _seed(AppDatabase db) async {
  final DateTime now = DateTime.now();
  DateTime d(int daysAgo, int h, int m) {
    final DateTime x = now.subtract(Duration(days: daysAgo));
    return DateTime(x.year, x.month, x.day, h, m);
  }

  const String syp = AppCurrency.syp;
  final List<Entry> list = <Entry>[
    Entry(type: EntryType.goods, party: 'أبو خالد', category: 'gravel', amount: 1500000, paid: 0, quantity: 1, unit: 'نقلة', details: 'بحص فولية', currency: syp, at: d(12, 9, 30)),
    Entry(type: EntryType.goods, party: 'أبو خالد', category: 'gravel', amount: 1450000, paid: 0, quantity: 1, unit: 'نقلة', details: 'بحص عدسية', currency: syp, at: d(8, 11, 5)),
    Entry(type: EntryType.pay, party: 'أبو خالد', category: 'gravel', amount: 2000000, settles: true, currency: syp, at: d(5, 13, 0)),
    Entry(type: EntryType.goods, party: 'معمل عدرا', category: 'cement', amount: 4200000, paid: 4200000, quantity: 100, unit: 'كيس', details: 'شمينتو بورتلاندي', currency: syp, at: d(10, 13, 15)),
    Entry(type: EntryType.goods, party: 'محمد الحلبي', category: 'cement', amount: 350, paid: 200, quantity: 40, unit: 'كيس', currency: AppCurrency.usd, at: d(7, 10, 0)),
    Entry(type: EntryType.pay, party: 'أحمد', category: 'labor', amount: 250000, details: 'يومية 5 أيام', currency: syp, at: d(9, 17, 0)),
    Entry(type: EntryType.pay, party: 'سامر', category: 'labor', amount: 250000, details: 'يومية 5 أيام', currency: syp, at: d(9, 17, 10)),
    Entry(type: EntryType.pay, party: 'أحمد', category: 'labor', amount: 300000, details: 'يومية 6 أيام مع ساعات إضافية', currency: syp, at: d(2, 17, 0)),
    Entry(type: EntryType.goods, party: 'محطة الكسوة', category: 'diesel', amount: 900000, paid: 900000, quantity: 200, unit: 'ليتر', currency: syp, at: d(6, 8, 45)),
    Entry(type: EntryType.sale, party: 'أبو محمود', product: 'b12', quantity: 1200, unitCost: 2100, unitPrice: 2600, truckCapacity: 600, tripFee: 150000, trips: 2, transportPayer: TransportPayer.customer, paid: 1500000, currency: syp, details: 'تسليم أرض البناء', at: d(11, 10, 30)),
    Entry(type: EntryType.collect, party: 'أبو محمود', amount: 1000000, settles: true, currency: syp, at: d(3, 12, 0)),
    Entry(type: EntryType.sale, party: 'المهندس سامي', product: 'b15', quantity: 800, unitCost: 2500, unitPrice: 3100, truckCapacity: 500, tripFee: 150000, trips: 2, transportPayer: TransportPayer.plant, currency: syp, at: d(4, 12, 0)),
    Entry(type: EntryType.sale, party: 'مقاولات النور', product: 'hourdi', quantity: 400, unitCost: 3000, unitPrice: 3700, paid: 0, currency: syp, at: d(1, 9, 15)),
    Entry(type: EntryType.sale, product: 'b12', quantity: 150, unitCost: 2100, unitPrice: 2650, currency: syp, at: d(0, 9, 40)),
    Entry(type: EntryType.pay, party: 'أبو علي', category: 'maintenance', amount: 200000, details: 'تصليح المكبس', currency: syp, at: d(0, 11, 20)),
    Entry(type: EntryType.collect, party: 'المهندس سامي', amount: 500, settles: false, details: 'إيجار المعدات', currency: AppCurrency.usd, at: d(1, 15, 0)),
  ];
  for (int day = 13; day >= 0; day -= 3) {
    list.add(Entry(type: EntryType.production, product: 'b12', quantity: 900, currency: syp, at: d(day, 18, 0)));
    list.add(Entry(type: EntryType.production, product: 'b15', quantity: 500, currency: syp, at: d(day, 18, 5)));
  }
  list.add(Entry(type: EntryType.production, product: 'hourdi', quantity: 1200, details: 'إنتاج أسبوع', currency: syp, at: d(6, 18, 0)));
  for (final Entry e in list) {
    await db.insertEntry(e);
  }
  await db.setSetting('sale_price_b12', '2600');
  await db.setSetting('sale_cost_b12', '2100');
  await db.setSetting('sale_truck_b12', '600');
  await db.setSetting('sale_trip_fee', '150000');
}

Widget _harness(AppController c, Widget home) {
  return AppScope(
    controller: c,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildTheme(),
      home: home,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await _settle(tester);
  final RenderRepaintBoundary boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(outDir).createSync(recursive: true);
    File('$outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  late AppController controller;
  late List<String> names;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final String dir = await getDatabasesPath();
    final File f = File('$dir/makbas_alsahn.db');
    if (f.existsSync()) f.deleteSync();
    controller = AppController(AppDatabase.instance);
    await controller.init();
    await _seed(AppDatabase.instance);
    names = await AppDatabase.instance.partyNames();
  });

  Future<void> prepare(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    await tester.runAsync(_loadFonts);
  }

  Future<void> shoot(WidgetTester tester, Widget home, String name) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _harness(controller, home)));
    await _shot(tester, key, name);
  }

  testWidgets('home', (WidgetTester tester) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: MakbasApp(controller: controller)));
    await _shot(tester, key, '01_home');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await _shot(tester, key, '02_home_bottom');
  });

  testWidgets('ledger', (WidgetTester tester) async {
    await shoot(tester, const LedgerScreen(), '03_ledger');
  });

  testWidgets('accounts', (WidgetTester tester) async {
    await shoot(tester, const AccountsScreen(), '04_accounts');
  });

  testWidgets('party', (WidgetTester tester) async {
    await shoot(tester, const PartyScreen(name: 'أبو محمود'), '05_party');
  });

  testWidgets('voice typing', (WidgetTester tester) async {
    await shoot(
      tester,
      const Scaffold(body: SafeArea(child: VoiceSheet(startTyping: true))),
      '06_voice_typing',
    );
  });

  testWidgets('voice confirm pay', (WidgetTester tester) async {
    final EntryDraft draft = CommandParser(knownParties: names).parse('سلمت أبو خالد مليون ونص حق بحص');
    await shoot(tester, EntryFormScreen(draft: draft), '07_voice_confirm_pay');
  });

  testWidgets('voice confirm sale', (WidgetTester tester) async {
    final EntryDraft draft = CommandParser(knownParties: names)
        .parse('بعت 1200 بلوك 12 لأبو محمود الحبة ب2600 والنقل على الزبون نقلتين كل نقلة 150 ألف وقبضت مليون');
    final GlobalKey key = GlobalKey();
    await prepare(tester);
    await tester.pumpWidget(RepaintBoundary(key: key, child: _harness(controller, EntryFormScreen(draft: draft))));
    await _shot(tester, key, '08_voice_confirm_sale');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await _shot(tester, key, '09_voice_confirm_sale_bottom');
  });

  testWidgets('voice confirm goods', (WidgetTester tester) async {
    final EntryDraft draft = CommandParser(knownParties: names)
        .parse('استلمت 100 كيس شمينتو من معمل عدرا بقيمة 4 مليون و200 ألف ودفعت مليونين');
    await shoot(tester, EntryFormScreen(draft: draft), '10_voice_confirm_goods');
  });

  testWidgets('new goods form', (WidgetTester tester) async {
    await shoot(tester, const EntryFormScreen(initialType: EntryType.goods), '11_form_goods');
  });

  testWidgets('settings', (WidgetTester tester) async {
    await shoot(tester, const SettingsScreen(), '12_settings');
  });

  testWidgets('pdfs', (WidgetTester tester) async {
    await prepare(tester);
    await tester.pumpWidget(_harness(controller, const SizedBox()));
    await tester.runAsync(() async {
      final AppDatabase db = AppDatabase.instance;
      final List<Entry> all = await db.allEntries();
      final DateTime now = DateTime.now();
      final List<Entry> recent = all.where((Entry e) => now.difference(e.at).inDays < 31).toList();
      Directory(outDir).createSync(recursive: true);
      final Map<String, PartyAccount> accounts = computeAccounts(all);
      File('$outDir/report.pdf').writeAsBytesSync(await buildPeriodReportPdf(
        periodLabel: monthTitle(now),
        entries: recent,
        accounts: accounts.values,
        fallbackCurrency: AppCurrency.syp,
      ));
      File('$outDir/report.txt').writeAsStringSync(buildPeriodText(
        periodLabel: monthTitle(now),
        s: PeriodSummary(recent),
        fallback: AppCurrency.syp,
      ));
      final PartyAccount acc = accounts[normalizeName('أبو محمود')]!;
      final List<Entry> pe = await db.partyEntries('أبو محمود');
      File('$outDir/account.pdf').writeAsBytesSync(
          await buildPartyStatementPdf(account: acc, entries: pe, fallbackCurrency: AppCurrency.syp));
      File('$outDir/account.txt').writeAsStringSync(buildPartyText(acc, pe, AppCurrency.syp));
      final Entry sale = all.firstWhere((Entry e) => e.type == EntryType.sale && e.party == 'أبو محمود');
      File('$outDir/invoice.pdf').writeAsBytesSync(await buildSaleInvoicePdf(sale, internal: false));
      File('$outDir/invoice_internal.pdf').writeAsBytesSync(await buildSaleInvoicePdf(sale, internal: true));
      final Entry goods = all.firstWhere((Entry e) => e.type == EntryType.goods);
      File('$outDir/receipt.pdf').writeAsBytesSync(await buildReceiptPdf(goods));
      File('$outDir/entry.txt').writeAsStringSync('${buildEntryText(sale)}\n\n${buildEntryText(goods)}');
    });
  });
}
