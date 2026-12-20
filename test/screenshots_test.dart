// يولّد لقطات شاشة وملف PDF تجريبي للمراجعة (يُشغَّل في GitHub Actions).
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
import 'package:makbas_alsahn/data/database.dart';
import 'package:makbas_alsahn/models/category.dart';
import 'package:makbas_alsahn/models/payment.dart';
import 'package:makbas_alsahn/screens/add_payment_screen.dart';
import 'package:makbas_alsahn/screens/report_screen.dart';
import 'package:makbas_alsahn/screens/settings_screen.dart';
import 'package:makbas_alsahn/state/app_state.dart';
import 'package:makbas_alsahn/theme.dart';
import 'package:makbas_alsahn/utils/format.dart';
import 'package:makbas_alsahn/utils/report_export.dart';
import 'package:makbas_alsahn/utils/report_pdf.dart';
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
  DateTime d(int day, int h, int m) => DateTime(now.year, now.month, day.clamp(1, 28), h, m);
  final List<Payment> list = <Payment>[
    Payment(category: 'gravel', name: 'أبو خالد السائق', amount: 1500000, currency: AppCurrency.syp, details: 'نقلة بحص فولية 12 متر', paidAt: d(2, 9, 30)),
    Payment(category: 'gravel', name: 'أبو خالد السائق', amount: 1450000, currency: AppCurrency.syp, details: 'نقلة بحص عدسية', paidAt: d(9, 11, 5)),
    Payment(category: 'cement', name: 'معمل عدرا', amount: 4200000, currency: AppCurrency.syp, details: '100 كيس شمينتو بورتلاندي، تسليم أرض المكبس', paidAt: d(4, 13, 15)),
    Payment(category: 'cement', name: 'محمد الحلبي', amount: 350, currency: AppCurrency.usd, details: '40 كيس', paidAt: d(12, 10, 0)),
    Payment(category: 'labor', name: 'أحمد', amount: 250000, currency: AppCurrency.syp, details: 'يومية 5 أيام', paidAt: d(6, 17, 0)),
    Payment(category: 'labor', name: 'سامر', amount: 250000, currency: AppCurrency.syp, details: 'يومية 5 أيام', paidAt: d(6, 17, 10)),
    Payment(category: 'labor', name: 'أحمد', amount: 300000, currency: AppCurrency.syp, details: 'يومية 6 أيام مع ساعات إضافية يوم الجمعة', paidAt: d(13, 17, 0)),
    Payment(category: 'diesel', name: 'محطة الكسوة', amount: 900000, currency: AppCurrency.syp, details: '200 ليتر للمولدة والمكبس', paidAt: d(8, 8, 45)),
  ];
  for (final Payment p in list) {
    await db.insertPayment(p);
  }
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
  for (int i = 0; i < 4; i++) {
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
  });

  Future<void> prepare(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    await tester.runAsync(_loadFonts);
  }

  testWidgets('home', (WidgetTester tester) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: MakbasApp(controller: controller)));
    await _shot(tester, key, '1_home');
  });

  testWidgets('add payment', (WidgetTester tester) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: _harness(controller, const AddPaymentScreen(category: PaymentCategory.gravel))),
    );
    await _shot(tester, key, '2_add_payment');
  });

  testWidgets('report', (WidgetTester tester) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _harness(controller, const ReportScreen())));
    await _shot(tester, key, '3_report');
  });

  testWidgets('settings', (WidgetTester tester) async {
    await prepare(tester);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: _harness(controller, const SettingsScreen())));
    await _shot(tester, key, '4_names');
  });

  testWidgets('pdf', (WidgetTester tester) async {
    await prepare(tester);
    await tester.pumpWidget(_harness(controller, const SizedBox()));
    await tester.runAsync(() async {
      final DateTime now = DateTime.now();
      final List<Payment> rows = await AppDatabase.instance
          .paymentsBetween(DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
      final Map<String, Map<String, double>> byCat = <String, Map<String, double>>{};
      final Map<String, double> grand = <String, double>{};
      for (final Payment p in rows) {
        addAmount(byCat.putIfAbsent(p.category, () => <String, double>{}), p.currency, p.amount);
        addAmount(grand, p.currency, p.amount);
      }
      final ReportSnapshot snap = ReportSnapshot(
        periodLabel: monthTitle(now),
        filterLabel: null,
        categoryTotals: byCat,
        grandTotals: grand,
        filteredTotals: grand,
        rows: rows,
        fallbackCurrency: AppCurrency.syp,
      );
      final Uint8List pdf = await buildReportPdf(snap);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/report.pdf').writeAsBytesSync(pdf);
      File('$outDir/report.txt').writeAsStringSync(buildReportText(snap));
    });
  });
}
