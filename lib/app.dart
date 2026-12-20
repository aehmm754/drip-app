import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'screens/production_screen.dart';
import 'screens/report_screen.dart';
import 'screens/sales_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

/// التطبيق: عربي بالكامل واتجاه من اليمين لليسار (RTL).
class MakbasApp extends StatelessWidget {
  const MakbasApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: MaterialApp(
        title: 'مكبس الصحن',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildTheme(),
        home: const MainShell(),
      ),
    );
  }
}

/// الهيكل الرئيسي: شريط تنقل سفلي بثلاث تبويبات.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: <Widget>[
            HomeScreen(
              onOpenReport: () => setState(() => _index = 3),
              onOpenSales: () => setState(() => _index = 1),
              onOpenProduction: () => setState(() => _index = 2),
            ),
            const SalesScreen(),
            const ProductionScreen(),
            const ReportScreen(),
            const SettingsScreen(),
          ],
        ),
        bottomNavigationBar: _BottomBar(
          index: _index,
          onSelect: (int i) => setState(() => _index = i),
        ),
      ),
    );
  }
}

/// شريط تنقل سفلي كحلي مع تبويب نشط برتقالي.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const List<(IconData, IconData, String)> _items = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    (Icons.point_of_sale_outlined, Icons.point_of_sale, 'المبيعات'),
    (Icons.factory_outlined, Icons.factory, 'الإنتاج'),
    (Icons.receipt_long_outlined, Icons.receipt_long, 'المصاريف'),
    (Icons.settings_outlined, Icons.settings, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(4, 8, 4, 8 + bottom),
      decoration: const BoxDecoration(
        color: AppColors.navyDark,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Color(0x401B3556), blurRadius: 18, offset: Offset(0, -4)),
        ],
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < _items.length; i++)
            Expanded(
              child: _BarItem(
                icon: index == i ? _items[i].$2 : _items[i].$1,
                label: _items[i].$3,
                selected: index == i,
                onTap: () => onSelect(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? AppColors.orange : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: selected ? AppColors.navyDark : Colors.white70,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.orange : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
