import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'kit.dart';
import 'product_sheet.dart';
import 'search_fav.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenCart;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenOrders;
  final ScrollController scroll;
  const HomeScreen({super.key, required this.onOpenCart, required this.onOpenSearch, required this.onOpenOrders, required this.scroll});
  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  String? activeCat;
  final _dealsKey = GlobalKey();
  final _filterKey = GlobalKey();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void selectCategory(String? id) {
    setState(() => activeCat = activeCat == id ? null : id);
    if (activeCat != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _filterKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic, alignment: .02);
      });
    }
  }

  void resetFilter() => setState(() => activeCat = null);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mq = MediaQuery.of(context);
    void open(Product p) => openProduct(context, p);
    void add(Product p) => quickAdd(context, p);

    Widget carousel(List<Product> items) => SizedBox(
          height: 352,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => ProductCard(p: items[i], width: 185, onOpen: open, onAdd: add),
          ),
        );

    final products = app.products;
    final deals = products.where((p) => p.isDeal || p.hasDiscount).toList();
    final best = products.where((p) => p.isBestSeller).toList();
    final news = products.where((p) => p.isNew).toList();
    final cat = activeCat == null ? null : app.categoryById(activeCat!);

    final sections = <Widget>[
      _Hero(onCta: () {
        final ctx = _dealsKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
      }),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 26, 12, 14),
        child: Wrap(
          alignment: WrapAlignment.center,
          runSpacing: 18,
          children: [
            for (final c in app.categories)
              SizedBox(
                width: (mq.size.width - 24) / 4,
                child: _CategoryCircle(cat: c, active: activeCat == c.id, onTap: () => selectCategory(c.id)),
              ),
          ],
        ),
      ),
      if (cat != null) ...[
        Padding(
          key: _filterKey,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
            child: Row(children: [
              Text('القسم المحدد: ', style: ts(14, w7, DripColors.stone500)),
              Expanded(child: Text(cat.name, overflow: TextOverflow.ellipsis, style: ts(14, w7, DripColors.brand))),
              Pill('عرض كل الأقسام', expand: false, height: 30, fontSize: 12, bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone200), onTap: resetFilter),
            ]),
          ),
        ),
        Builder(builder: (_) {
          final items = products.where((p) => p.categoryId == cat.id).toList();
          if (items.isEmpty) return const EmptyNote('لا توجد منتجات في هذا القسم حالياً.');
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 14, mainAxisExtent: 352),
            itemCount: items.length,
            itemBuilder: (_, i) => ProductCard(p: items[i], onOpen: open, onAdd: add),
          );
        }),
      ] else ...[
        _PromoBanner(),
        const KitSection(),
        if (deals.isNotEmpty) ...[
          Padding(
            key: _dealsKey,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
            child: const SectionTitle('عروض Drip', subtitle: 'خصومات مختارة على أدوات القهوة المقطرة لفترة محدودة'),
          ),
          carousel(deals),
        ],
        _PaymentBanner(),
        for (final c in app.categories)
          Builder(builder: (_) {
            final items = products.where((p) => p.categoryId == c.id).toList();
            if (items.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: ts(20, w9)),
                        const SizedBox(height: 4),
                        Container(width: 40, height: 4, decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(4))),
                      ]),
                    ),
                    Pill('عرض المزيد', expand: false, height: 32, fontSize: 12, bg: DripColors.brandSoft, fg: DripColors.brand, onTap: () {
                      selectCategory(c.id);
                    }),
                  ]),
                ),
                carousel(items),
              ]),
            );
          }),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 30, 16, 18),
          child: const SectionTitle('الأكثر طلباً في Drip', subtitle: 'منتجات اختارها عشاق القهوة المختصة وطلبوها أكثر'),
        ),
        carousel(best.isNotEmpty ? best : products.take(6).toList()),
        if (news.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 30, 16, 18),
            child: const SectionTitle('وصل حديثاً', subtitle: 'أحدث الأدوات والمحاصيل المضافة لمتجرنا'),
          ),
          carousel(news),
        ],
      ],
      const SizedBox(height: 28),
      _Footer(onTrack: widget.onOpenOrders),
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      drawer: MenuDrawer(onCategory: (id) {
        Navigator.pop(context);
        if (id == null) {
          resetFilter();
        } else {
          setState(() => activeCat = null);
          selectCategory(id);
        }
      }, onTrack: () {
        Navigator.pop(context);
        widget.onOpenOrders();
      }),
      body: Column(children: [
        _Header(
          onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          onSearch: widget.onOpenSearch,
          onCart: widget.onOpenCart,
          onLogo: () {
            resetFilter();
            widget.scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
          },
        ),
        Expanded(
          child: !app.hasData
              ? (app.syncing || !app.ready
                  ? const Center(child: CircularProgressIndicator(color: DripColors.brand))
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const LIcon(Lu.store, size: 40, color: DripColors.stone300),
                          const SizedBox(height: 12),
                          Text('تعذّر تحميل المتجر، تحقّق من الإنترنت', textAlign: TextAlign.center, style: ts(14, w8, DripColors.stone500)),
                          const SizedBox(height: 14),
                          Pill('إعادة المحاولة', expand: false, onTap: () => app.sync()),
                        ]),
                      ),
                    ))
              : RefreshIndicator(
                  color: DripColors.brand,
                  onRefresh: () => app.sync(),
                  child: ListView(controller: widget.scroll, padding: EdgeInsets.only(bottom: 110 + mq.padding.bottom), children: sections),
                ),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onMenu, onSearch, onCart, onLogo;
  const _Header({required this.onMenu, required this.onSearch, required this.onCart, required this.onLogo});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final top = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(12, top, 12, 0),
      decoration: const BoxDecoration(color: Color(0xF2FFFFFF), border: Border(bottom: BorderSide(color: DripColors.stone100))),
      child: SizedBox(
        height: 64,
        child: Stack(alignment: Alignment.center, children: [
          GestureDetector(onTap: onLogo, child: Image.asset('assets/images/logo-text.webp', height: 40)),
          Row(children: [
            RoundIconButton(Lu.menu, onTap: onMenu, fg: DripColors.brand, iconSize: 24),
            const SizedBox(width: 4),
            RoundIconButton(Lu.search, onTap: onSearch),
            const Spacer(),
            RoundIconButton(Lu.heart, onTap: () => openFavorites(context), badge: app.favorites.length),
            const SizedBox(width: 4),
            RoundIconButton(Lu.shoppingCart, onTap: onCart, fg: DripColors.brand, badge: app.cartCount),
          ]),
        ]),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final VoidCallback onCta;
  const _Hero({required this.onCta});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final h = app.hero;
    final img = safeImageUrl(h['image']);
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(fit: StackFit.expand, children: [
        Container(color: DripColors.stone950),
        img.isEmpty ? Image.asset('assets/images/hero.webp', fit: BoxFit.cover) : NetImage(img, fit: BoxFit.cover, fallbackAsset: 'assets/images/hero.webp'),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xCC000000), Color(0x59000000), Color(0x40000000)]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0x33FFFFFF))),
              child: Text(strOf(h['badge'], 'الآن في Drip'), style: ts(12, w6, DripColors.orange100)),
            ),
            const SizedBox(height: 12),
            Text(strOf(h['title'], 'اكتشف أحدث أدوات القهوة المقطرة الاحترافية'),
                textAlign: TextAlign.center,
                style: ts(24, w8, Colors.white, 1.3).copyWith(shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)])),
            const SizedBox(height: 8),
            Text(strOf(h['subtitle']), textAlign: TextAlign.center, style: ts(12, FontWeight.w400, DripColors.stone200, 1.6)),
            const SizedBox(height: 18),
            Pill(strOf(h['ctaText'], 'تسوّق الآن'),
                expand: false, height: 42, icon: Lu.arrowLeft, iconAfter: true, onTap: onCta, shadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))]),
          ]),
        ),
      ]),
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  final Category cat;
  final bool active;
  final VoidCallback onTap;
  const _CategoryCircle({required this.cat, required this.active, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 78,
          height: 78,
          transform: active ? Matrix4.translationValues(0, -3, 0) : Matrix4.identity(),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: DripColors.brand, width: active ? 3.0 : 2.0),
            boxShadow: active ? const [BoxShadow(color: Color(0x739A3815), blurRadius: 22, offset: Offset(0, 10), spreadRadius: -8)] : null,
          ),
          child: ClipOval(
            child: Stack(fit: StackFit.expand, children: [
              Container(color: DripColors.brand),
              Transform.scale(scale: 1.3, child: Image.asset('assets/images/pattern.webp', fit: BoxFit.cover)),
              Center(
                child: FractionallySizedBox(
                  widthFactor: .84,
                  heightFactor: .84,
                  child: ClipOval(child: Container(color: const Color(0xF2FFFFFF), child: NetImage(cat.image, fit: BoxFit.cover))),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(cat.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12, w7, DripColors.stone800, 1.35)),
      ]),
    );
  }
}

class _PromoBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pr = app.promo;
    final code = strOf(pr['code']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: DripColors.brand, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 4))]),
        child: Stack(children: [
          const Positioned(left: -40, top: -40, child: PatternDeco(size: 144, opacity: .1, white: true)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFF34D399), shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(strOf(pr['title'], 'عروض Drip الحصرية متاحة الآن'), style: ts(14, w8, Colors.white))),
                  ]),
                  const SizedBox(height: 2),
                  Text(strOf(pr['subtitle']), style: ts(12, FontWeight.w400, const Color(0xE6FFEDD5))),
                ]),
              ),
              const SizedBox(width: 12),
              Pill(strOf(pr['btnText'], 'انسخ الكود'),
                  expand: false,
                  height: 36,
                  fontSize: 12,
                  bg: Colors.white,
                  fg: DripColors.brand,
                  icon: Lu.arrowLeft,
                  iconAfter: true,
                  onTap: () {
                    if (code.isEmpty) {
                      showToast(strOf(pr['subtitle'], 'أهلا وسهلا بك في متجر Drip'));
                      return;
                    }
                    Clipboard.setData(ClipboardData(text: code));
                    showToast('تم نسخ كود الخصم: $code');
                  }),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _PaymentBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pb = app.paymentBanner;
    Widget box(IconData i, Color bg, Color fg, String t, String s) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xB3E7E5E4))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)), child: Center(child: LIcon(i, size: 19, color: fg))),
            const SizedBox(width: 9),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: ts(12, w9)), Text(s, style: ts(11, FontWeight.w400, DripColors.stone500))]),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xCCE7E5E4)),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFAF3EE), Color(0xFFF2E4DA)]),
        ),
        child: Stack(children: [
          const Positioned(left: -48, bottom: -48, child: PatternDeco(size: 190, opacity: .1)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Chip2('التوصيل لجميع المحافظات السورية', bg: Colors.white, fg: DripColors.brand, size: 12, border: const BorderSide(color: DripColors.orange200)),
              const SizedBox(height: 8),
              Text(strOf(pb['title'], 'ادفع بالطريقة التي تريحك'), textAlign: TextAlign.center, style: ts(19, w9, DripColors.stone900, 1.4)),
              const SizedBox(height: 4),
              Text(strOf(pb['desc']), textAlign: TextAlign.center, style: ts(12, FontWeight.w400, DripColors.stone600, 1.6)),
              const SizedBox(height: 16),
              Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                box(Lu.qrCode, DripColors.brandSoft, DripColors.brand, 'شام كاش', 'تحويل فوري + وصل'),
                box(Lu.banknote, DripColors.emerald50, DripColors.emerald700, 'عند الاستلام', 'دفع نقدي'),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final VoidCallback onTrack;
  const _Footer({required this.onTrack});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    Widget link(IconData i, Color ic, String t, VoidCallback f, {bool ltr = false}) => GestureDetector(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: DripColors.stone900, borderRadius: BorderRadius.circular(99), border: Border.all(color: DripColors.stone800)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              LIcon(i, size: 14, color: ic),
              const SizedBox(width: 6),
              Text(t, textDirection: ltr ? TextDirection.ltr : null, style: ts(12, w6, DripColors.stone200)),
            ]),
          ),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: DripColors.stone950),
      child: Stack(children: [
        const Positioned(left: -64, top: -64, child: PatternDeco(size: 224, opacity: .05, white: true)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 36, 16, 28),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/images/logo.webp', width: 56, height: 56)),
              const SizedBox(width: 12),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Drip Coffee Tools', style: ts(18, w9, Colors.white)),
                  Text('متجرك المختص لأدوات القهوة المقطرة في سوريا', style: ts(12, FontWeight.w400, DripColors.stone400)),
                ]),
              ),
            ]),
            const SizedBox(height: 20),
            Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
              link(Lu.phone, const Color(0xFFFB923C), app.phoneDisplay, () => openUrl('tel:+${app.whatsapp}'), ltr: true),
              link(Lu.instagram, const Color(0xFFF472B6), '@drip.syr', () => openUrl(app.instagramUrl)),
              Pill('تتبع طلبك', expand: false, height: 34, fontSize: 12, onTap: onTrack),
            ]),
            const SizedBox(height: 18),
            Container(height: 1, color: DripColors.stone800),
            const SizedBox(height: 16),
            Text('© 2026 Drip. جميع الحقوق محفوظة.', style: ts(12, FontWeight.w400, DripColors.stone500)),
          ]),
        ),
      ]),
    );
  }
}

class MenuDrawer extends StatefulWidget {
  final void Function(String?) onCategory;
  final VoidCallback onTrack;
  const MenuDrawer({super.key, required this.onCategory, required this.onTrack});
  @override
  State<MenuDrawer> createState() => _MenuDrawerState();
}

class _MenuDrawerState extends State<MenuDrawer> {
  final expanded = <String>{};
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    Widget action(IconData i, String t, VoidCallback f, {bool ltr = false}) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [
              LIcon(i, size: 18, color: DripColors.brand),
              const SizedBox(width: 10),
              Expanded(child: Text(t, textDirection: ltr ? TextDirection.ltr : null, textAlign: TextAlign.right, style: ts(13.5, w7, DripColors.stone700))),
            ]),
          ),
        );
    return Drawer(
      backgroundColor: Colors.white,
      width: 320,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Image.asset('assets/images/logo-text.webp', height: 38),
              const Spacer(),
              RoundIconButton(Lu.x, onTap: () => Navigator.pop(context), bg: DripColors.stone100, size: 36, iconSize: 18),
            ]),
          ),
          const Divider(height: 1, color: DripColors.stone100),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
              Padding(padding: const EdgeInsets.fromLTRB(6, 4, 6, 8), child: Text('أقسام المتجر', style: ts(12, w8, DripColors.stone400))),
              InkWell(
                onTap: () => widget.onCategory(null),
                borderRadius: BorderRadius.circular(12),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Text('جميع المنتجات', style: ts(14, w7, DripColors.stone700))),
              ),
              for (final c in app.categories) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => expanded.contains(c.id) ? expanded.remove(c.id) : expanded.add(c.id)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(children: [
                      ClipOval(child: SizedBox(width: 28, height: 28, child: NetImage(c.image, fit: BoxFit.cover))),
                      const SizedBox(width: 10),
                      Expanded(child: Text(c.name, overflow: TextOverflow.ellipsis, style: ts(14, w7, DripColors.stone700))),
                      Text('${app.products.where((p) => p.categoryId == c.id).length}', style: ts(11, w7, DripColors.stone400)),
                      const SizedBox(width: 6),
                      AnimatedRotation(turns: expanded.contains(c.id) ? .5 : 0, duration: const Duration(milliseconds: 200), child: const LIcon(Lu.chevronDown, size: 16, color: DripColors.stone400)),
                    ]),
                  ),
                ),
                if (expanded.contains(c.id))
                  Container(
                    margin: const EdgeInsets.only(right: 16, bottom: 8),
                    padding: const EdgeInsets.only(right: 10),
                    decoration: const BoxDecoration(border: Border(right: BorderSide(color: DripColors.stone100, width: 2))),
                    child: Column(children: [
                      for (final p in app.products.where((p) => p.categoryId == c.id))
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.pop(context);
                            openProduct(context, p);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                            child: Row(children: [
                              Container(
                                width: 28,
                                height: 28,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(8), border: Border.all(color: DripColors.stone100)),
                                child: NetImage(p.image),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(p.name, overflow: TextOverflow.ellipsis, style: ts(12, w7, DripColors.stone700))),
                              Text(fmtUSDText(p.price), style: ts(12, w8, DripColors.brand)),
                            ]),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Pill('عرض كل منتجات ${c.name}', height: 32, fontSize: 12, bg: DripColors.brandSoft, fg: DripColors.brand, icon: Lu.arrowLeft, iconAfter: true, onTap: () => widget.onCategory(c.id)),
                      ),
                    ]),
                  ),
              ],
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: DripColors.stone100)),
              action(Lu.packageSearch, 'تتبع حالة طلبك', widget.onTrack),
              action(Lu.heart, 'قائمة المفضلة', () {
                Navigator.pop(context);
                openFavorites(context);
              }),
              action(Lu.instagram, 'حسابنا على إنستغرام (@drip.syr)', () => openUrl(app.instagramUrl)),
              action(Lu.phone, app.phoneDisplay, () => openUrl('tel:+${app.whatsapp}')),
              action(Lu.messageCircle, 'تواصل عبر واتساب', () => openUrl('https://wa.me/${app.whatsapp}')),
            ]),
          ),
        ]),
      ),
    );
  }
}
