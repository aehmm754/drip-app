import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'state/app_state.dart';
import 'theme.dart';
import 'ui/accounts_screen.dart';
import 'ui/home_screen.dart';
import 'ui/ledger_screen.dart';

/// التطبيق: عربي بالكامل (من اليمين لليسار).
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

/// ثلاث تبويبات فقط: الرئيسية، السجل، الحسابات.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final GlobalKey<LedgerScreenState> _ledgerKey = GlobalKey<LedgerScreenState>();

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: <Widget>[
            HomeScreen(
              onOpenLedger: () => _go(1),
              onOpenAccounts: () => _go(2),
              onSearch: () {
                _go(1);
                _ledgerKey.currentState?.focusSearch();
              },
            ),
            LedgerScreen(key: _ledgerKey),
            const AccountsScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _go,
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'السجل',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_alt_outlined),
              selectedIcon: Icon(Icons.people_alt_rounded),
              label: 'الحسابات',
            ),
          ],
        ),
      ),
    );
  }
}
