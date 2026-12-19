import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'product_sheet.dart';

class SearchScreen extends StatefulWidget {
  final FocusNode focus;
  const SearchScreen({super.key, required this.focus});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  String q = '';

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mq = MediaQuery.of(context);
    final term = normalizeArabic(q);
    final matches = term.isEmpty
        ? app.products
        : app.products.where((p) => normalizeArabic('${p.name} ${p.brand} ${p.desc}').contains(term)).toList();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(16, mq.padding.top + 10, 16, 12),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: DripColors.stone100))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('البحث', style: ts(22, w9)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              focusNode: widget.focus,
              onChanged: (v) => setState(() => q = v),
              textInputAction: TextInputAction.search,
              style: ts(14, w7),
              decoration: fieldDeco('ابحث عن قمع V60، طاحونة، محصول قهوة، ماتشا...',
                      prefix: const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: LIcon(Lu.search, size: 18, color: DripColors.stone400)))
                  .copyWith(
                prefixIconConstraints: const BoxConstraints(minWidth: 40),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => setState(() {
                              ctrl.clear();
                              q = '';
                            }),
                        icon: const LIcon(Lu.x, size: 18, color: DripColors.stone400)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: matches.isEmpty
              ? const EmptyNote('لم يتم العثور على منتجات مطابقة')
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 110 + mq.padding.bottom),
                  itemCount: matches.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = matches[i];
                    final syp = app.fmtSYP(p.price);
                    return Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: DripColors.stone100)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => openProduct(context, p),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(children: [
                            Container(
                              width: 52,
                              height: 52,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(12)),
                              child: NetImage(p.image),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w7)),
                                Text.rich(TextSpan(children: [
                                  TextSpan(text: fmtUSDText(p.price), style: ts(12.5, w9, DripColors.brand)),
                                  if (syp.isNotEmpty) TextSpan(text: '   $syp', style: ts(11, w7, DripColors.stone500)),
                                ])),
                              ]),
                            ),
                            const LIcon(Lu.chevronLeft, size: 16, color: DripColors.stone400),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

Future<void> openFavorites(BuildContext context) => showDripSheet(context, const FavoritesSheet());

class FavoritesSheet extends StatelessWidget {
  const FavoritesSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = app.products.where((p) => app.isFav(p.id)).toList();
    return SheetFrame(
      title: 'المفضلة',
      sub: items.isEmpty ? null : '${items.length} منتجات',
      body: items.isEmpty
          ? const EmptyNote('قائمة المفضلة فارغة حالياً')
          : Column(children: [
              for (final p in items)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: DripColors.stone200)),
                  child: Row(children: [
                    GestureDetector(
                      onTap: () => openProduct(context, p),
                      child: Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(12)),
                        child: NetImage(p.image),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w7)),
                        Text.rich(TextSpan(children: [
                          TextSpan(text: fmtUSDText(p.price), style: ts(14, w9, DripColors.brand)),
                          if (app.fmtSYP(p.price).isNotEmpty) TextSpan(text: '  ${app.fmtSYP(p.price)}', style: ts(11, w7, DripColors.stone500)),
                        ])),
                        const SizedBox(height: 6),
                        Row(children: [
                          Pill('أضف للسلة', expand: false, height: 28, fontSize: 11, onTap: () => quickAdd(context, p)),
                          const SizedBox(width: 8),
                          Pill('حذف', expand: false, height: 28, fontSize: 11, bg: DripColors.stone100, fg: DripColors.stone600, onTap: () => app.toggleFav(p.id)),
                        ]),
                      ]),
                    ),
                  ]),
                ),
            ]),
    );
  }
}
