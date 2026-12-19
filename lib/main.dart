import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/config.dart';
import 'core/store.dart';
import 'screens/cart_screen.dart';
import 'screens/home.dart';
import 'screens/orders.dart';
import 'screens/search_fav.dart';
import 'ui/icons.dart';
import 'ui/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light));
  final state = AppState();
  unawaited(state.init());
  runApp(DripApp(state: state));
}

class DripApp extends StatelessWidget {
  final AppState state;
  const DripApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(seedColor: DripColors.brand, primary: DripColors.brand, surface: Colors.white),
      scaffoldBackgroundColor: Colors.white,
      splashFactory: InkSparkle.splashFactory,
      textSelectionTheme: const TextSelectionThemeData(cursorColor: DripColors.brand, selectionHandleColor: DripColors.brand, selectionColor: Color(0x339A3815)),
    );
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Drip',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        navigatorKey: navKey,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Cairo', bodyColor: DripColors.stone900, displayColor: DripColors.stone900)),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  bool splash = true;
  bool splashGone = false;
  final homeScroll = ScrollController();
  final searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    ShellNav.goHome = () => go(0);
    ShellNav.goOrders = () => go(3);
    ShellNav.goCart = () => go(2);
    Timer(const Duration(milliseconds: 2100), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  void dispose() {
    homeScroll.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void go(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (i == tab && i == 0 && homeScroll.hasClients) {
      homeScroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    }
    setState(() => tab = i);
    if (i == 1) Future.delayed(const Duration(milliseconds: 120), () => searchFocus.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mq = MediaQuery.of(context);
    final pages = [
      HomeScreen(onOpenCart: () => go(2), onOpenSearch: () => go(1), onOpenOrders: () => go(3), scroll: homeScroll),
      SearchScreen(focus: searchFocus),
      CartScreen(isTab: true, onShop: () => go(0), onOrders: () => go(3)),
      OrdersScreen(onLogin: () => go(4)),
      AccountScreen(onOrders: () => go(3)),
    ];
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0);
      },
      child: Material(
        color: Colors.white,
        child: Stack(children: [
        Positioned.fill(child: IndexedStack(index: tab, children: pages)),
        Positioned(
          left: 12,
          right: 12,
          bottom: mq.padding.bottom > 0 ? mq.padding.bottom - 8 : 10,
          child: _TabBar(tab: tab, cartCount: app.cartCount, onTap: go),
        ),
        if (!splashGone)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !splash,
              child: AnimatedOpacity(
                opacity: splash ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 500),
                onEnd: () => setState(() => splashGone = true),
                child: GestureDetector(onTap: () => setState(() => splash = false), child: const SplashView()),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final int tab;
  final int cartCount;
  final void Function(int) onTap;
  const _TabBar({required this.tab, required this.cartCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Lu.house, 'الرئيسية'),
      (Lu.search, 'البحث'),
      (Lu.shoppingBag, 'السلة'),
      (Lu.package, 'طلباتي'),
      (Lu.userRound, 'حسابي'),
    ];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(color: Color(0x66280F05), blurRadius: 34, offset: Offset(0, 14), spreadRadius: -12),
          BoxShadow(color: Color(0x14280F05), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: const Color(0x8CFFFFFF)),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xB8FFFFFF), Color(0x99FFFFFF), Color(0xA8FFFFFF)],
                stops: [0, .55, 1],
              ),
            ),
            child: Row(children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: 54,
                      decoration: BoxDecoration(
                        color: tab == i ? const Color(0x8CFFFFFF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: tab == i ? const [BoxShadow(color: Color(0x1F280F05), blurRadius: 10, offset: Offset(0, 2))] : null,
                      ),
                      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          LIcon(items[i].$1, size: 22, color: tab == i ? DripColors.brand : DripColors.stone800),
                          const SizedBox(height: 1),
                          Text(items[i].$2, style: ts(10.5, w8, tab == i ? DripColors.brand : DripColors.stone800, 1.3)),
                        ]),
                        if (i == 2 && cartCount > 0)
                          Positioned(
                            top: 3,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Transform.translate(
                                offset: const Offset(-14, 0),
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 18),
                                  height: 18,
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 2)),
                                  alignment: Alignment.center,
                                  child: Text('$cartCount', style: ts(9.5, w8, Colors.white, 1.1)),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// شاشة البداية — نفس دخولية الموقع (لون البراند + اللوغو + الزخرفة)
class SplashView extends StatelessWidget {
  const SplashView({super.key});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Material(
      color: DripColors.brand,
      child: Stack(children: [
        Positioned(
          left: -size.width * .2,
          top: size.height * .08,
          child: Opacity(opacity: .12, child: Image.asset('assets/images/splash-pattern.webp', width: size.width * 1.4)),
        ),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutBack,
            builder: (context, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .4 + .6 * v, child: child)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(borderRadius: BorderRadius.circular(36), child: Image.asset('assets/images/logo.webp', width: 168, height: 168)),
              const SizedBox(height: 18),
              Text('أدوات القهوة المقطرة والمختصة', style: ts(15, w8, const Color(0xFFFFF2EC))),
              const SizedBox(height: 18),
              SizedBox(
                width: 110,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1600),
                    curve: Curves.easeInOut,
                    builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 3, backgroundColor: const Color(0x33FFF2EC), color: const Color(0xFFFFF2EC)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
