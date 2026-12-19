import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';
import 'invoice.dart';
import 'search_fav.dart';

const _orderSteps = [
  ('new', 'استلمنا طلبك', Lu.inbox),
  ('confirmed', 'تم التأكيد', Lu.badgeCheck),
  ('shipped', 'تم الشحن', Lu.truck),
  ('delivered', 'تم التسليم', Lu.packageCheck),
];
const _statusLabel = {'new': 'قيد المراجعة', 'confirmed': 'تم التأكيد', 'shipped': 'تم الشحن', 'delivered': 'تم التسليم', 'rejected': 'ملغي'};
const _babelEvent = {
  'Created': 'تم إنشاء الشحنة لدى بابل',
  'ChangedReceiver': 'تم تعديل بيانات المستلم',
  'ArrivedToHub': 'وصلت الشحنة إلى مركز',
  'EnRoute': 'الشحنة في الطريق',
  'DeliveryContact': 'محاولة تواصل معك لتسليم الطلب',
  'DeliveryFailed': 'تعذّر التسليم',
  'CreatedFollowupShipment': 'تم إنشاء شحنة متابعة',
  'OutForDelivery': 'خرجت الشحنة للتوصيل',
  'Delivered': 'تم تسليم الشحنة',
  'ReturnedToSender': 'أُعيدت الشحنة للمتجر',
  'Disposed': 'تم إتلاف الشحنة',
  'ShipmentLost': 'الشحنة مفقودة',
};
const _kind = {'cancel': 'إلغاء الطلب', 'edit': 'تعديل الكميات', 'add': 'إضافة منتجات'};

List<Map<String, dynamic>> _maps(dynamic v) => v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];

// =====================================================================
// طلباتي
// =====================================================================
class OrdersScreen extends StatefulWidget {
  final VoidCallback onLogin;
  const OrdersScreen({super.key, required this.onLogin});
  @override
  State<OrdersScreen> createState() => OrdersScreenState();
}

class OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> orders = [];
  bool loading = false;
  bool loaded = false;
  bool hasAccount = true;
  String error = '';
  final live = <String, Map<String, dynamic>>{};
  String? _token;

  Future<void> reload({bool silent = false}) async {
    final app = AppScope.read(context);
    final c = app.customer;
    if (c == null) return;
    if (!silent) setState(() => loading = true);
    try {
      final r = await app.customerRpc('customer_orders', {'p_token': c.token});
      if (!mounted) return;
      if (r is! Map || r['ok'] != true) {
        if (r is Map && r['error'] == 'AUTH_REQUIRED') {
          app.setCustomer(null);
          showToast('انسجل دخول لحسابك من جهاز تاني، فطلعت من هون');
          return;
        }
        throw ApiError('ERR');
      }
      if (r['name'] != null || r['phone'] != null) {
        final nc = Customer.fromJson({'token': c.token, 'name': strOf(r['name'], c.name), 'phone': strOf(r['phone'], c.phone)});
        if (nc != null && (nc.name != c.name || nc.phone != c.phone)) app.setCustomer(nc);
      }
      setState(() {
        orders = _maps(r['orders']);
        hasAccount = r['has_account'] == true;
        error = '';
        loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر تحميل الطلبات، تحقّق من الإنترنت وحاول مجدداً');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = app.customer;
    final mq = MediaQuery.of(context);
    if (c != null && c.token != _token) {
      _token = c.token;
      WidgetsBinding.instance.addPostFrameCallback((_) => reload());
    }
    if (c == null) {
      _token = null;
      if (orders.isNotEmpty) orders = [];
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      body: Column(children: [
        _TabHeader(title: 'طلباتي', sub: c == null ? 'تتبّع طلباتك ووصول الشحنة' : '${c.name.isEmpty ? 'أهلاً بك' : c.name}${c.phone.isNotEmpty ? ' · ${maskPhone(c.phone)}' : ''}'),
        Expanded(
          child: RefreshIndicator(
            color: DripColors.brand,
            onRefresh: () => reload(silent: true),
            child: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, 110 + mq.padding.bottom), children: [
              if (c == null)
                Card2(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(18)),
                      child: const Center(child: LIcon(Lu.packageSearch, size: 28, color: DripColors.brand)),
                    ),
                    const SizedBox(height: 12),
                    Text('طلباتك كلها بمكان واحد', style: ts(16, w9)),
                    const SizedBox(height: 6),
                    Text('سجّل دخولك باسمك ورقمك لتشوف كل طلباتك وتلغي أو تعدّل أو تضيف عليها.', textAlign: TextAlign.center, style: ts(12, w7, DripColors.stone500, 1.6)),
                    const SizedBox(height: 14),
                    Pill('تسجيل الدخول', onTap: widget.onLogin),
                    const SizedBox(height: 8),
                    Pill('تتبع طلب برقم الجوال', bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone300), onTap: () => openTrack(context)),
                  ]),
                )
              else ...[
                if (loaded && !hasAccount) ...[AccountBanner(customer: c, onDone: reload), const SizedBox(height: 12)],
                if (loading && orders.isEmpty)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 50), child: Center(child: CircularProgressIndicator(color: DripColors.brand)))
                else if (error.isNotEmpty && orders.isEmpty)
                  EmptyNote(error)
                else if (orders.isEmpty)
                  const EmptyNote('لا توجد طلبات بعد.')
                else
                  for (final o in orders) ...[
                    OrderCard(order: o, live: live[strOf(o['id'])], onChanged: () => reload(silent: true), onLive: (t) => setState(() => live[strOf(o['id'])] = t)),
                    const SizedBox(height: 12),
                  ],
                const SizedBox(height: 4),
                _LinkOrder(onLinked: reload),
                const SizedBox(height: 10),
                TextButton(onPressed: () => app.logout(), child: Text('تسجيل الخروج من هذا الجهاز', style: ts(12, w8, DripColors.stone400))),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

class _TabHeader extends StatelessWidget {
  final String title;
  final String sub;
  const _TabHeader({required this.title, required this.sub});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 20, 12),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: DripColors.stone100))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ts(22, w9)),
        if (sub.isNotEmpty) Text(sub, style: ts(12, w7, DripColors.stone500)),
      ]),
    );
  }
}

class OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final Map<String, dynamic>? live;
  final VoidCallback onChanged;
  final void Function(Map<String, dynamic>) onLive;
  const OrderCard({super.key, required this.order, this.live, required this.onChanged, required this.onLive});

  String _money(AppState app, dynamic v) {
    final n = numOf(v);
    return order['is_governorates'] == false && app.fmtSYP(n).isNotEmpty ? app.fmtSYP(n) : fmtUSDText(n);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = order;
    final id = strOf(o['id']);
    final status = strOf(o['status']);
    final rejected = status == 'rejected';
    final idx = _orderSteps.indexWhere((s) => s.$1 == status);
    final items = _maps(o['items']);
    final changes = _maps(o['changes']);
    final pending = changes.where((ch) => ch['status'] == 'pending').toList();
    final history = changes.where((ch) => ch['status'] != 'pending').toList();
    final total = numOf(o['total']);
    final syp = app.fmtSYP(total);
    final totalTxt = (o['is_governorates'] == false && syp.isNotEmpty) ? syp : (syp.isNotEmpty ? '${fmtUSDText(total)} · $syp' : fmtUSDText(total));
    final canMod = o['can_edit_direct'] == true || o['can_request'] == true;
    final canAdd = o['can_add'] == true;
    final qtyTotal = items.fold<int>(0, (s, x) => s + intOf(x['qty']));

    Widget shipBox = const SizedBox.shrink();
    if (strOf(o['awb_number']).isNotEmpty) {
      final timeline = <(String, String)>[];
      final updates = live == null ? null : _maps(live!['updates']);
      if (updates != null && updates.isNotEmpty) {
        for (final u in updates.reversed) {
          timeline.add((strOf(u['text']), [strOf(u['location']), fmtDateTimeAr(u['time'])].where((e) => e.isNotEmpty).join(' · ')));
        }
      } else {
        for (final e in _maps(o['events']).reversed) {
          final t = _babelEvent[strOf(e['type'])] ?? strOf(e['type']);
          timeline.add(('$t${strOf(e['hub']).isNotEmpty ? ' (${e['hub']})' : ''}', [strOf(e['reason']), fmtDateTimeAr(e['time'])].where((x) => x.isNotEmpty).join(' · ')));
        }
      }
      final statusLine = strOf(live?['statusText'], strOf(o['shipping_status'], 'تم إنشاء الشحنة'));
      shipBox = Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xCCE7E5E4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _iconBox(Lu.truck),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('بابل إكسبريس · ${strOf(o['awb_number'])}', style: ts(11, w7, DripColors.stone500)),
                Text(_babelEvent[statusLine] ?? statusLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w9)),
              ]),
            ),
            _RefreshTrack(orderId: id, onLive: onLive),
          ]),
          if (timeline.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < timeline.length && i < 12; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6, left: 8, right: 2),
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: i == 0 ? DripColors.brand : DripColors.stone300,
                      shape: BoxShape.circle,
                      boxShadow: i == 0 ? const [BoxShadow(color: DripColors.orange100, spreadRadius: 4)] : null,
                    ),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(timeline[i].$1, style: ts(12, w8, i == 0 ? DripColors.stone900 : DripColors.stone600)),
                      if (timeline[i].$2.isNotEmpty) Text(timeline[i].$2, style: ts(11, w7, DripColors.stone400)),
                    ]),
                  ),
                ]),
              ),
          ],
        ]),
      );
    } else if (strOf(o['wadily_order_number']).isNotEmpty || strOf(o['wadily_service_name']).isNotEmpty) {
      final wnum = strOf(o['wadily_order_number']);
      shipBox = Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xCCE7E5E4))),
        child: Row(children: [
          _iconBox(Lu.bike),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('وديلي${wnum.isNotEmpty ? ' · $wnum' : ''}', style: ts(11, w7, DripColors.stone500)),
              Text(wnum.isNotEmpty ? 'الطلب مع مندوب وديلي' : (o['wadily_service_kind'] == 'economy' ? 'توصيل توفيري — خلال يومين' : 'توصيل فوري — بنفس اليوم'), style: ts(14, w9)),
            ]),
          ),
        ]),
      );
    } else if (o['is_governorates'] == true && !rejected && status != 'delivered') {
      shipBox = Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xCCE7E5E4))),
        child: Text('سيظهر رقم بوليصة بابل وخطوات الشحن هنا فور تسليم الطلب لشركة الشحن.', style: ts(12, w7, DripColors.stone500, 1.5)),
      );
    }

    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(id, textDirection: TextDirection.ltr, style: ts(14, w9, DripColors.brand)),
              Text('${strOf(o['order_date'])}${strOf(o['city']).isNotEmpty ? ' · ${o['city']}' : ''}', style: ts(11, w7, DripColors.stone400)),
            ]),
          ),
          Chip2(_statusLabel[status] ?? status,
              size: 11,
              bg: rejected ? DripColors.red50 : (status == 'delivered' ? DripColors.emerald50 : DripColors.brandSoft),
              fg: rejected ? DripColors.red700 : (status == 'delivered' ? DripColors.emerald700 : DripColors.brand)),
        ]),
        if (rejected)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: DripColors.red50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.red100)),
            child: Text(o['cancelled_by'] == 'customer' ? 'ألغيت هذا الطلب.' : 'تم إلغاء هذا الطلب. للاستفسار تواصل معنا عبر واتساب.', style: ts(12, w7, DripColors.red700)),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < _orderSteps.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: i <= idx ? DripColors.brand : DripColors.stone100, shape: BoxShape.circle),
                        child: Center(child: LIcon(_orderSteps[i].$3, size: 16, color: i <= idx ? Colors.white : DripColors.stone400)),
                      ),
                      const SizedBox(height: 6),
                      Container(height: 4, decoration: BoxDecoration(color: i <= idx ? DripColors.brand : DripColors.stone100, borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 6),
                      Text(_orderSteps[i].$2, textAlign: TextAlign.center, style: ts(10.5, w8, i <= idx ? DripColors.stone900 : DripColors.stone400, 1.3)),
                    ]),
                  ),
                ),
            ]),
          ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: strOf(it['name'])),
                    if (strOf(it['weight_label']).isNotEmpty || strOf(it['color']).isNotEmpty)
                      TextSpan(text: ' (${[strOf(it['weight_label']), strOf(it['color'])].where((e) => e.isNotEmpty).join(' · ')})', style: ts(12, FontWeight.w500, DripColors.stone400)),
                  ]), style: ts(12, FontWeight.w500, DripColors.stone700)),
                ),
                Text('×${intOf(it['qty'], 1)}', style: ts(12, w7, DripColors.stone500)),
              ]),
            ),
        ],
        for (final ch in pending)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: DripColors.amber50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.amber200)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const LIcon(Lu.hourglass, size: 14, color: DripColors.amber800),
                const SizedBox(width: 6),
                Expanded(child: Text('${_kind[ch['kind']] ?? ''} — بانتظار موافقة المتجر', style: ts(12, w9, DripColors.amber800))),
                _WithdrawBtn(changeId: intOf(ch['id']), onDone: onChanged),
              ]),
              if (ch['kind'] != 'cancel') ...[const SizedBox(height: 6), ..._changeItems(ch, DripColors.amber900)],
              if (ch['amount'] != null && ch['kind'] != 'cancel')
                Text('${numOf(ch['amount']) > 0 ? '+' : ''}${_money(app, ch['amount'])} تقريباً', style: ts(11, w8, DripColors.amber900)),
            ]),
          ),
        if (numOf(o['cod_fee']) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(child: Text('رسوم الدفع عند الاستلام', style: ts(11, w7, DripColors.stone500))),
              Text(fmtUSDText(numOf(o['cod_fee'])), style: ts(11, w7, DripColors.stone500)),
            ]),
          ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: DripColors.stone100),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('الإجمالي', style: ts(12, w7, DripColors.stone500))),
          Text(totalTxt, style: ts(13, w9)),
        ]),
        const SizedBox(height: 12),
        Pill('الفاتورة', height: 40, fontSize: 12, icon: Lu.receiptText, bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone200), onTap: () => openInvoice(context, o)),
        if (canMod || canAdd) ...[
          const SizedBox(height: 10),
          Row(children: [
            if (canMod && qtyTotal > 1) ...[
              Expanded(
                  child: Pill('تعديل', height: 40, fontSize: 11.5, icon: Lu.pencil, bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone200), onTap: () => _openEdit(context))),
              const SizedBox(width: 8),
            ],
            if (canAdd) ...[
              Expanded(
                  child: Pill('أضف منتجات', height: 40, fontSize: 11.5, icon: Lu.plus, bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone200), onTap: () => _openAdd(context))),
              const SizedBox(width: 8),
            ],
            if (canMod)
              Expanded(child: Pill('إلغاء', height: 40, fontSize: 11.5, icon: Lu.circleX, bg: DripColors.red50, fg: DripColors.red700, border: const BorderSide(color: DripColors.red200), onTap: () => _openCancel(context))),
          ]),
          const SizedBox(height: 6),
          Text(
            o['can_request'] == true
                ? 'طلبك مأكّد: أي إلغاء أو تعديل بيوصل للمتجر للموافقة.'
                : '${canMod ? 'فيك تلغي أو تنقّص مباشرة لحد ما نأكّد الطلب. ' : ''}الإضافة بتوصل للمتجر للموافقة.',
            style: ts(10.5, w7, DripColors.stone400, 1.5),
          ),
        ],
        shipBox,
        if (history.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text('سجل التعديلات (${history.length})', style: ts(11.5, w8, DripColors.stone500)),
              children: [
                for (final ch in history) _HistoryRow(ch: ch, money: (v) => _money(app, v)),
              ],
            ),
          ),
      ]),
    );
  }

  Widget _iconBox(IconData i) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: DripColors.stone200)),
        child: Center(child: LIcon(i, size: 16, color: DripColors.brand)),
      );

  void _openCancel(BuildContext context) => showDripSheet(context, _CancelSheet(order: order)).then((v) {
        if (v == true) onChanged();
      });
  void _openEdit(BuildContext context) => showDripSheet(context, _EditSheet(order: order)).then((v) {
        if (v == true) onChanged();
      });
  void _openAdd(BuildContext context) => showDripSheet(context, _AddSheet(order: order)).then((v) {
        if (v == true) onChanged();
      });
}

List<Widget> _changeItems(Map<String, dynamic> ch, Color c) {
  return _maps(ch['items']).map((x) {
    final opt = [strOf(x['weight_label']), strOf(x['color'])].where((e) => e.isNotEmpty).join(' · ');
    final nm = '${strOf(x['name'])}${opt.isNotEmpty ? ' ($opt)' : ''}';
    final line = ch['kind'] == 'edit' ? '$nm: ${intOf(x['to']) == 0 ? 'انحذف' : 'من ${strOf(x['from'])} إلى ${strOf(x['to'])}'}' : '${strOf(x['qty'])}× $nm';
    return Text('• $line', style: ts(11, w7, c.withValues(alpha: .85), 1.5));
  }).toList();
}

class _HistoryRow extends StatelessWidget {
  final Map<String, dynamic> ch;
  final String Function(dynamic) money;
  const _HistoryRow({required this.ch, required this.money});
  @override
  Widget build(BuildContext context) {
    final st = strOf(ch['status']);
    final (label, bg, fg, border) = switch (st) {
      'approved' => ('وافق المتجر', DripColors.emerald50, DripColors.emerald700, DripColors.emerald200),
      'rejected' => ('رفض المتجر', DripColors.red50, DripColors.red700, DripColors.red200),
      'applied' => ('تم', DripColors.stone50, DripColors.stone600, DripColors.stone200),
      'withdrawn' => ('انسحب', DripColors.stone50, DripColors.stone400, DripColors.stone200),
      _ => (st, DripColors.stone50, DripColors.stone600, DripColors.stone200),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_kind[ch['kind']] ?? '', style: ts(11.5, w9, fg))),
          Text(label, style: ts(11.5, w9, fg)),
        ]),
        if (ch['kind'] != 'cancel') ..._changeItems(ch, fg),
        if (strOf(ch['admin_note']).isNotEmpty) Text('ملاحظة المتجر: ${ch['admin_note']}', style: ts(11, w7, fg)),
        Text(fmtDateTimeAr(ch['decided_at'] ?? ch['created_at']), style: ts(10.5, w7, fg.withValues(alpha: .6))),
      ]),
    );
  }
}

class _RefreshTrack extends StatefulWidget {
  final String orderId;
  final void Function(Map<String, dynamic>) onLive;
  const _RefreshTrack({required this.orderId, required this.onLive});
  @override
  State<_RefreshTrack> createState() => _RefreshTrackState();
}

class _RefreshTrackState extends State<_RefreshTrack> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Pill('تحديث', expand: false, height: 34, fontSize: 11, icon: Lu.refreshCw, bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone200), loading: busy, onTap: () async {
      final c = app.customer;
      if (c == null) return;
      setState(() => busy = true);
      try {
        final (code, d) = await Api.function('babel-proxy', {'action': '/customerTrack', 'token': c.token, 'orderId': widget.orderId});
        if (code < 200 || code >= 300 || d is! Map || d['status'] != 'success') throw ApiError(d is Map ? strOf(d['errorMessage'], 'ERR') : 'ERR');
        if (d['tracking'] is Map) {
          widget.onLive(Map<String, dynamic>.from(d['tracking'] as Map));
        } else {
          showToast('لم يتم تسليم الطلب لشركة الشحن بعد');
        }
      } catch (e) {
        showToast(e.toString() != 'ERR' ? e.toString() : 'تعذّر تحديث التتبع الآن');
      }
      if (mounted) setState(() => busy = false);
    });
  }
}

class _WithdrawBtn extends StatelessWidget {
  final int changeId;
  final VoidCallback onDone;
  const _WithdrawBtn({required this.changeId, required this.onDone});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return GestureDetector(
      onTap: () async {
        final c = app.customer;
        if (c == null) return;
        try {
          final r = await app.customerRpc('customer_withdraw_change', {'p_token': c.token, 'p_change_id': changeId});
          showToast(r is Map && r['ok'] == true ? 'سحبت الطلب' : (r is Map ? strOf(r['error'], 'تعذّر السحب') : 'تعذّر السحب'));
        } catch (_) {
          showToast('تعذّر الاتصال');
        }
        onDone();
      },
      child: Text('سحب الطلب', style: ts(11, w8, DripColors.amber900).copyWith(decoration: TextDecoration.underline)),
    );
  }
}

void _afterChange(dynamic r, String okDirect, String okReq) {
  if (r is Map && r['change_id'] != null) Api.notifyPush({'type': 'order_change', 'changeId': intOf(r['change_id'])});
  final msg = r is Map && r['applied'] == true ? okDirect : okReq;
  if (msg.isNotEmpty) showToast(msg);
}

// ---------------- إلغاء ----------------
class _CancelSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  const _CancelSheet({required this.order});
  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final note = TextEditingController();
  String err = '';
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = widget.order;
    final direct = o['can_edit_direct'] == true;
    return SheetFrame(
      title: 'إلغاء الطلب',
      sub: strOf(o['id']),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InfoBox(
          '${direct ? 'رح ينلغى الطلب مباشرة.' : 'طلبك مأكّد، فرح يوصل طلب الإلغاء للمتجر وبيرد عليك.'}${o['payment_method'] == 'shamcash' ? '\nدفعت بشام كاش: منتواصل معك لنرجعلك المبلغ.' : ''}',
          bg: direct ? DripColors.red50 : DripColors.amber50,
          border: direct ? DripColors.red100 : DripColors.amber200,
          fg: direct ? DripColors.red700 : DripColors.amber900,
        ),
        const SizedBox(height: 10),
        TextField(controller: note, maxLines: 2, maxLength: 300, style: ts(13, w7), decoration: fieldDeco('سبب الإلغاء (اختياري)').copyWith(counterText: '')),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: ts(12, w8, DripColors.red600))),
      ]),
      footer: Pill(direct ? 'إلغاء الطلب' : 'إرسال طلب الإلغاء', bg: DripColors.red600, loading: busy, onTap: () async {
        final c = app.customer;
        if (c == null) return;
        setState(() => busy = true);
        try {
          final r = await app.customerRpc('customer_cancel_order', {'p_token': c.token, 'p_order_id': strOf(o['id']), 'p_note': note.text});
          if (r is! Map || r['ok'] != true) {
            setState(() {
              err = r is Map ? strOf(r['error'], 'تعذّر الإلغاء') : 'تعذّر الإلغاء';
              busy = false;
            });
            return;
          }
          _afterChange(r, 'تم إلغاء الطلب', 'انبعت طلب الإلغاء للمتجر ⏳');
          if (mounted) Navigator.pop(context, true);
        } catch (_) {
          setState(() {
            err = 'تعذّر الاتصال، حاول مجدداً';
            busy = false;
          });
        }
      }),
    );
  }
}

// ---------------- تعديل الكميات ----------------
class _EditSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  const _EditSheet({required this.order});
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final items = _maps(widget.order['items']);
  late final qty = items.map((x) => intOf(x['qty'])).toList();
  final note = TextEditingController();
  String err = '';
  bool busy = false;

  String _money(AppState app, num v) => widget.order['is_governorates'] == false && app.fmtSYP(v).isNotEmpty ? app.fmtSYP(v) : fmtUSDText(v);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = widget.order;
    double sum = 0, orig = 0;
    for (var i = 0; i < items.length; i++) {
      sum += numOf(items[i]['price']) * qty[i];
      orig += numOf(items[i]['price']) * intOf(items[i]['qty']);
    }
    final touchedBundle = List.generate(items.length, (i) => strOf(items[i]['bundle']).isNotEmpty && qty[i] < intOf(items[i]['qty'])).any((e) => e);
    final changed = List.generate(items.length, (i) => qty[i] != intOf(items[i]['qty'])).any((e) => e);
    final all0 = qty.every((q) => q == 0);
    return SheetFrame(
      title: 'تعديل الطلب',
      sub: strOf(o['id']),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('نقّص الكمية أو احذف منتج. لزيادة الكمية استعمل «أضف منتجات».', style: ts(11, w7, DripColors.stone500, 1.5)),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: qty[i] == 0 ? const Color(0x99FEF2F2) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: qty[i] == 0 ? DripColors.red100 : DripColors.stone200),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(strOf(items[i]['name']),
                      style: ts(13.5, w8, qty[i] == 0 ? DripColors.stone400 : DripColors.stone900).copyWith(decoration: qty[i] == 0 ? TextDecoration.lineThrough : null)),
                  Text(
                    [
                      [strOf(items[i]['weight_label']), strOf(items[i]['color'])].where((e) => e.isNotEmpty).join(' · '),
                      _money(app, numOf(items[i]['price'])),
                      if (strOf(items[i]['bundle']).isNotEmpty) 'ضمن البكج',
                    ].where((e) => e.isNotEmpty).join(' · '),
                    style: ts(11, w7, DripColors.stone400),
                  ),
                ]),
              ),
              QtyStepper(
                qty: qty[i],
                trashAtOne: true,
                onPlus: qty[i] >= intOf(items[i]['qty']) ? null : () => setState(() => qty[i]++),
                onMinus: qty[i] <= 0 ? null : () => setState(() => qty[i]--),
              ),
            ]),
          ),
        if (touchedBundle) const InfoBox('إذا شلت قطعة من البكج بيروح خصم البكج.'),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('مجموع المنتجات', style: ts(12, w8, DripColors.stone600))),
          if (sum < orig) ...[Text(_money(app, orig), style: ts(12, w7, DripColors.stone400).copyWith(decoration: TextDecoration.lineThrough)), const SizedBox(width: 6)],
          Text(_money(app, sum), style: ts(12, w8, DripColors.stone600)),
        ]),
        const SizedBox(height: 10),
        TextField(controller: note, maxLines: 2, maxLength: 300, style: ts(13, w7), decoration: fieldDeco('ملاحظة (اختياري)').copyWith(counterText: '')),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: ts(12, w8, DripColors.red600))),
      ]),
      footer: all0
          ? Pill('شلت كل المنتجات؟ ألغِ الطلب', bg: DripColors.red600, onTap: () {
              final nav = Navigator.of(context);
              nav.pop();
              showDripSheet(nav.context, _CancelSheet(order: o));
            })
          : Pill(o['can_edit_direct'] == true ? 'حفظ التعديل' : 'إرسال طلب التعديل',
              bg: changed ? DripColors.brand : DripColors.stone200,
              fg: changed ? Colors.white : DripColors.stone500,
              loading: busy,
              onTap: !changed
                  ? null
                  : () async {
                      final c = app.customer;
                      if (c == null) return;
                      setState(() => busy = true);
                      try {
                        final r = await app.customerRpc('customer_edit_order', {'p_token': c.token, 'p_order_id': strOf(o['id']), 'p_qty': qty, 'p_note': note.text});
                        if (r is! Map || r['ok'] != true) {
                          setState(() {
                            err = r is Map ? strOf(r['error'], 'تعذّر التعديل') : 'تعذّر التعديل';
                            busy = false;
                          });
                          return;
                        }
                        _afterChange(r, 'تم تعديل طلبك ✅', 'انبعت طلب التعديل للمتجر ⏳');
                        if (mounted) Navigator.pop(context, true);
                      } catch (_) {
                        setState(() {
                          err = 'تعذّر الاتصال، حاول مجدداً';
                          busy = false;
                        });
                      }
                    }),
    );
  }
}

// ---------------- إضافة منتجات ----------------
class _AddLine {
  final String id, name, color, weight;
  final double price;
  int qty;
  _AddLine(this.id, this.name, this.price, this.qty, this.color, this.weight);
}

class _AddSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  const _AddSheet({required this.order});
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final lines = <_AddLine>[];
  final note = TextEditingController();
  String q = '';
  Product? pick;
  String pColor = '', pWeight = '';
  int pQty = 1;
  String err = '';
  bool busy = false;

  String _money(AppState app, num v) => widget.order['is_governorates'] == false && app.fmtSYP(v).isNotEmpty ? app.fmtSYP(v) : fmtUSDText(v);
  int _lineQty(Product p, String color, String weight) => lines.where((l) => l.id == p.id && l.color == color && l.weight == weight).fold(0, (s, l) => s + l.qty);

  void _choose(Product p) {
    final c = p.colors.where((c) => p.effectiveStock(c.name) > 0).firstOrNull;
    final w = p.options.where((o) => p.effectiveStock(c?.name ?? '', o.label) > 0).firstOrNull;
    setState(() {
      pick = p;
      pColor = c?.name ?? '';
      pWeight = w?.label ?? '';
      pQty = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = widget.order;
    final sum = lines.fold<double>(0, (s, l) => s + l.price * l.qty);
    Widget main;
    final p = pick;
    if (p != null) {
      final avail = p.effectiveStock(pColor, pWeight) - _lineQty(p, pColor, pWeight);
      Widget opt(String label, bool sel, bool disabled, VoidCallback f) => Opacity(
            opacity: disabled ? .3 : 1.0,
            child: GestureDetector(
              onTap: disabled ? null : f,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: sel ? DripColors.brand : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: sel ? Colors.transparent : DripColors.stone200)),
                child: Text(label, style: ts(12, w7, sel ? Colors.white : DripColors.stone800)),
              ),
            ),
          );
      main = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(width: 64, height: 64, color: DripColors.stone100, child: NetImage(p.image, fit: BoxFit.cover))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: ts(14, w9)),
                Text(_money(app, p.unitPrice(pWeight)), style: ts(12, w8, DripColors.brand)),
              ]),
            ),
          ]),
          if (p.colors.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in p.colors) opt(c.name, pColor == c.name, p.effectiveStock(c.name, pWeight) <= 0, () => setState(() {
                    pColor = c.name;
                    pQty = 1;
                  })),
            ]),
          ],
          if (p.options.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final w in p.options) opt(w.label, pWeight == w.label, p.effectiveStock(pColor, w.label) <= 0, () => setState(() {
                    pWeight = w.label;
                    pQty = 1;
                  })),
            ]),
          ],
          const SizedBox(height: 10),
          Row(children: [
            QtyStepper(qty: pQty, onPlus: pQty >= avail || pQty >= 20 ? null : () => setState(() => pQty++), onMinus: pQty <= 1 ? null : () => setState(() => pQty--)),
            const Spacer(),
            Pill('رجوع', expand: false, height: 36, fontSize: 12, bg: DripColors.stone100, fg: DripColors.stone600, onTap: () => setState(() => pick = null)),
            const SizedBox(width: 8),
            Pill(avail <= 0 ? 'نفدت الكمية' : 'أضف',
                expand: false,
                height: 36,
                fontSize: 12,
                onTap: avail <= 0 || (p.colors.isNotEmpty && pColor.isEmpty) || (p.options.isNotEmpty && pWeight.isEmpty)
                    ? null
                    : () => setState(() {
                          final ex = lines.where((l) => l.id == p.id && l.color == pColor && l.weight == pWeight).firstOrNull;
                          if (ex != null) {
                            ex.qty = (ex.qty + pQty).clamp(1, 20);
                          } else {
                            lines.add(_AddLine(p.id, p.name, p.unitPrice(pWeight), pQty, pColor, pWeight));
                          }
                          pick = null;
                          q = '';
                        })),
          ]),
        ]),
      );
    } else {
      final nq = normalizeArabic(q);
      final list = app.products.where((x) => x.id != 'featured_kit' && x.effectiveStock() > 0).where((x) => nq.isEmpty || normalizeArabic(x.name).contains(nq)).take(40).toList();
      main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          onChanged: (v) => setState(() => q = v),
          style: ts(13, w7),
          decoration: fieldDeco('دوّر على منتج…', prefix: const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: LIcon(Lu.search, size: 16, color: DripColors.stone400)))
              .copyWith(prefixIconConstraints: const BoxConstraints(minWidth: 40)),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty) const EmptyNote('ما لقينا منتج بهالاسم'),
        for (final pr in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: DripColors.stone200)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _choose(pr),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(width: 48, height: 48, color: DripColors.stone100, child: NetImage(pr.image, fit: BoxFit.cover))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(pr.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w8)),
                        Text(_money(app, pr.price), style: ts(12, w7, DripColors.brand)),
                      ]),
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(color: DripColors.brandSoft, shape: BoxShape.circle),
                      child: const Center(child: LIcon(Lu.plus, size: 16, color: DripColors.brand)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    }
    return SheetFrame(
      title: 'أضف منتجات على الطلب',
      sub: strOf(o['id']),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (lines.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('رح تنضاف على طلبك:', style: ts(12, w9, DripColors.brand)),
              const SizedBox(height: 6),
              for (var i = 0; i < lines.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(
                      child: Text('${lines[i].name}${lines[i].weight.isNotEmpty || lines[i].color.isNotEmpty ? ' (${[lines[i].weight, lines[i].color].where((e) => e.isNotEmpty).join(' · ')})' : ''}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w7, DripColors.stone800)),
                    ),
                    QtyStepper(
                      qty: lines[i].qty,
                      trashAtOne: true,
                      onPlus: () => setState(() {
                        final pr = app.productById(lines[i].id);
                        final av = pr == null ? 0 : pr.effectiveStock(lines[i].color, lines[i].weight);
                        lines[i].qty = (lines[i].qty + 1).clamp(0, av < 20 ? av : 20);
                      }),
                      onMinus: () => setState(() {
                        lines[i].qty--;
                        if (lines[i].qty <= 0) lines.removeAt(i);
                      }),
                    ),
                  ]),
                ),
            ]),
          ),
        main,
        const SizedBox(height: 10),
        TextField(controller: note, maxLines: 2, maxLength: 300, style: ts(13, w7), decoration: fieldDeco('ملاحظة للمتجر (اختياري)').copyWith(counterText: '')),
        Text('الإضافة بتوصل للمتجر للموافقة، والسعر بيتأكد وقت الموافقة. أجرة التوصيل بتضل نفسها.', style: ts(10.5, w7, DripColors.stone400, 1.5)),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: ts(12, w8, DripColors.red600))),
      ]),
      footer: Pill(lines.isEmpty ? 'اختار منتج لتضيفه' : 'إرسال طلب الإضافة · +${_money(app, sum)}',
          bg: lines.isEmpty ? DripColors.stone200 : DripColors.brand,
          fg: lines.isEmpty ? DripColors.stone500 : Colors.white,
          loading: busy,
          onTap: lines.isEmpty
              ? null
              : () async {
                  final c = app.customer;
                  if (c == null) return;
                  setState(() => busy = true);
                  try {
                    final r = await app.customerRpc('customer_request_add', {
                      'p_token': c.token,
                      'p_order_id': strOf(o['id']),
                      'p_items': lines.map((l) => {'id': l.id, 'qty': l.qty, 'color': l.color, 'weight_label': l.weight}).toList(),
                      'p_note': note.text,
                    });
                    if (r is! Map || r['ok'] != true) {
                      setState(() {
                        err = r is Map ? strOf(r['error'], 'تعذّر الإرسال') : 'تعذّر الإرسال';
                        busy = false;
                      });
                      return;
                    }
                    _afterChange(r, '', 'انبعت طلب الإضافة للمتجر ⏳');
                    if (mounted) Navigator.pop(context, true);
                  } catch (_) {
                    setState(() {
                      err = 'تعذّر الاتصال، حاول مجدداً';
                      busy = false;
                    });
                  }
                }),
    );
  }
}

// ---------------- إضافة طلب سابق ----------------
class _LinkOrder extends StatefulWidget {
  final Future<void> Function() onLinked;
  const _LinkOrder({required this.onLinked});
  @override
  State<_LinkOrder> createState() => _LinkOrderState();
}

class _LinkOrderState extends State<_LinkOrder> {
  bool open = false, busy = false;
  final id = TextEditingController();
  final phone = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!open) {
      return Pill('+ أضف طلباً سابقاً', bg: Colors.white, fg: DripColors.stone700, border: const BorderSide(color: DripColors.stone300), fontSize: 12, onTap: () => setState(() => open = true));
    }
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('أضف طلباً سابقاً', style: ts(14, w9)),
        const SizedBox(height: 6),
        Text('أدخل رقم الطلب ورقم الجوال الذي طلبت به، ليُضاف الطلب إلى «طلباتي».', style: ts(12, w7, DripColors.stone500, 1.6)),
        const SizedBox(height: 10),
        TextField(controller: id, textDirection: TextDirection.ltr, textCapitalization: TextCapitalization.characters, style: ts(13, w7), decoration: fieldDeco('رقم الطلب مثل DRP-12345678')),
        const SizedBox(height: 8),
        TextField(controller: phone, textDirection: TextDirection.ltr, keyboardType: TextInputType.phone, style: ts(13, w7), decoration: fieldDeco('رقم الجوال')),
        const SizedBox(height: 10),
        Pill('إضافة الطلب', loading: busy, onTap: () async {
          final raw = id.text.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
          final norm = RegExp(r'^\d{6,10}$').hasMatch(raw) ? 'DRP-$raw' : raw;
          if (!RegExp(r'^DRP-\d{6,10}$').hasMatch(norm) || phone.text.replaceAll(RegExp(r'\D'), '').length < 9) {
            showToast('أدخل رقم الطلب ورقم الجوال بشكل صحيح');
            return;
          }
          setState(() => busy = true);
          final r = await app.linkOrderToCustomer(norm, phone.text.trim());
          if (!mounted) return;
          setState(() => busy = false);
          if (r == true) {
            showToast('تمت إضافة الطلب ✅');
            id.clear();
            phone.clear();
            setState(() => open = false);
            await widget.onLinked();
          } else {
            showToast(r is String ? r : 'تعذّر إضافة الطلب، حاول مجدداً');
          }
        }),
      ]),
    );
  }
}

// =====================================================================
// تتبع طلب برقم الجوال
// =====================================================================
Future<void> openTrack(BuildContext context) => showDripSheet(context, const TrackSheet());

class TrackSheet extends StatefulWidget {
  const TrackSheet({super.key});
  @override
  State<TrackSheet> createState() => _TrackSheetState();
}

class _TrackSheetState extends State<TrackSheet> {
  final q = TextEditingController();
  List<Map<String, dynamic>>? results;
  String msg = '';
  bool busy = false;

  Future<void> _search() async {
    final v = q.text.trim();
    if (v.length < 6) {
      setState(() => msg = 'يرجى إدخال رقم الطلب أو رقم الهاتف كاملاً (6 خانات على الأقل).');
      return;
    }
    setState(() {
      busy = true;
      msg = '';
    });
    try {
      final d = await Api.rpc('track_drip_order', {'p_query': v});
      setState(() {
        results = _maps(d);
        if (results!.isEmpty) msg = 'لم يتم العثور على طلبات مطابقة لهذا الرقم.';
      });
    } catch (_) {
      setState(() => msg = 'تعذّر البحث الآن، تحقّق من الإنترنت.');
    }
    setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    const steps = [('new', 'جديد'), ('confirmed', 'تم التأكيد'), ('shipped', 'تم الشحن'), ('delivered', 'تم الاستلام')];
    return SheetFrame(
      title: 'تتبع حالة طلبك',
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: TextField(controller: q, onSubmitted: (_) => _search(), style: ts(13, w7), decoration: fieldDeco('أدخل رقم الهاتف أو رقم الطلب...'))),
          const SizedBox(width: 8),
          SizedBox(width: 80, child: Pill('بحث', height: 46, loading: busy, onTap: _search)),
        ]),
        if (msg.isNotEmpty) EmptyNote(msg),
        for (final o in results ?? <Map<String, dynamic>>[])
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: DripColors.stone50, borderRadius: BorderRadius.circular(16), border: Border.all(color: DripColors.stone200)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(strOf(o['id']), style: ts(14, w9, DripColors.brand))),
                Text(strOf(o['order_date']), style: ts(12, FontWeight.w500, DripColors.stone500)),
              ]),
              const SizedBox(height: 4),
              Text('${strOf(o['customer_name'])} — ${strOf(o['city'])} (${fmtUSDText(numOf(o['total']))})', style: ts(12, w7, DripColors.stone700)),
              const SizedBox(height: 10),
              if (o['status'] == 'rejected')
                InfoBox('تم إلغاء / رفض هذا الطلب', bg: DripColors.red50, border: DripColors.red100, fg: DripColors.red600)
              else
                Row(children: [
                  for (var i = 0; i < steps.length; i++)
                    Builder(builder: (_) {
                      final cur = steps.indexWhere((s) => s.$1 == o['status']);
                      final on = i <= cur;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(children: [
                            Container(height: 6, decoration: BoxDecoration(color: on ? DripColors.brand : DripColors.stone200, borderRadius: BorderRadius.circular(6))),
                            const SizedBox(height: 4),
                            Text(steps[i].$2, style: ts(10, w7, on ? DripColors.brand : DripColors.stone400)),
                          ]),
                        ),
                      );
                    }),
                ]),
            ]),
          ),
      ]),
    );
  }
}

// =====================================================================
// حسابي
// =====================================================================
class AccountScreen extends StatefulWidget {
  final VoidCallback onOrders;
  const AccountScreen({super.key, required this.onOrders});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Map<String, dynamic>? info;
  bool changeUser = false;
  String? _token;

  Future<void> _load() async {
    final app = AppScope.read(context);
    final c = app.customer;
    if (c == null) return;
    try {
      final r = await app.customerRpc('customer_orders', {'p_token': c.token});
      if (!mounted) return;
      if (r is Map && r['ok'] != true && r['error'] == 'AUTH_REQUIRED') {
        app.setCustomer(null);
        showToast('انسجل دخول لحسابك من جهاز تاني، فطلعت من هون');
        return;
      }
      if (r is Map && r['ok'] == true) {
        setState(() => info = {'has_account': r['has_account'] == true, 'count': _maps(r['orders']).length});
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = app.customer;
    final mq = MediaQuery.of(context);
    if (c != null && c.token != _token) {
      _token = c.token;
      info = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    if (c == null) _token = null;
    Widget menuItem(IconData i, String t, VoidCallback f, {String? trailing}) => InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              LIcon(i, size: 20, color: DripColors.brand),
              const SizedBox(width: 12),
              Expanded(child: Text(t, style: ts(14, w8, DripColors.stone800))),
              if (trailing != null) ...[Text(trailing, style: ts(12, w7, DripColors.stone400)), const SizedBox(width: 6)],
              const LIcon(Lu.chevronLeft, size: 16, color: DripColors.stone300),
            ]),
          ),
        );
    return Scaffold(
      backgroundColor: const Color(0xFFF6F1ED),
      body: Column(children: [
        _TabHeader(title: 'حسابي', sub: c == null ? 'ادخل باسمك ورقم هاتفك' : maskPhone(c.phone)),
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, 110 + mq.padding.bottom), children: [
            if (c == null) ...[
              const AuthForm(),
            ] else ...[
              Card2(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(color: DripColors.brand, shape: BoxShape.circle),
                    child: Center(child: Text((c.name.trim().isEmpty ? 'D' : c.name.trim().characters.first), style: ts(26, w9, Colors.white))),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name.isEmpty ? 'زبون Drip' : c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, w9)),
                      Text(maskPhone(c.phone), textDirection: TextDirection.ltr, style: ts(12, w7, DripColors.stone500)),
                      if (info != null)
                        Row(children: [
                          LIcon(info!['has_account'] == true ? Lu.shieldCheck : Lu.shieldAlert, size: 14, color: info!['has_account'] == true ? DripColors.emerald700 : DripColors.amber700),
                          const SizedBox(width: 4),
                          Text(info!['has_account'] == true ? 'حسابك مفعّل' : 'الحساب على هالجهاز بس', style: ts(11, w8, info!['has_account'] == true ? DripColors.emerald700 : DripColors.amber700)),
                        ]),
                    ]),
                  ),
                ]),
              ),
              if (info != null && (info!['has_account'] != true || changeUser)) ...[
                const SizedBox(height: 12),
                AccountBanner(
                    customer: c,
                    change: info!['has_account'] == true,
                    onDone: () async {
                      setState(() => changeUser = false);
                      await _load();
                    }),
              ],
              const SizedBox(height: 12),
              Card2(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  menuItem(Lu.package, 'طلباتي', widget.onOrders, trailing: info == null ? null : '${info!['count']}'),
                  const Divider(height: 1, color: DripColors.stone100),
                  menuItem(Lu.packageSearch, 'تتبع طلب برقم الجوال', () => openTrack(context)),
                  const Divider(height: 1, color: DripColors.stone100),
                  menuItem(Lu.heart, 'المفضلة', () => openFavorites(context)),
                  if (info != null && info!['has_account'] == true) ...[
                    const Divider(height: 1, color: DripColors.stone100),
                    menuItem(Lu.keyRound, 'تغيير اسم الدخول', () => setState(() => changeUser = !changeUser)),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 12),
            const SupportCard(),
            if (c != null) ...[
              const SizedBox(height: 12),
              Pill('تسجيل الخروج', bg: Colors.white, fg: DripColors.red600, border: const BorderSide(color: DripColors.red200), onTap: () => app.logout()),
            ],
          ]),
        ),
      ]),
    );
  }
}

class SupportCard extends StatelessWidget {
  const SupportCard({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const LIcon(Lu.headset, size: 20, color: DripColors.brand),
          const SizedBox(width: 8),
          Text('تواصل مع الدعم', style: ts(14, w9)),
        ]),
        const SizedBox(height: 4),
        Text('عندك سؤال عن طلب أو منتج؟ احكينا.', style: ts(11, w7, DripColors.stone500)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Pill('واتساب', height: 44, bg: DripColors.whatsapp, icon: Lu.messageCircle, onTap: () => openUrl('https://wa.me/${app.whatsapp}'))),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              decoration: const ShapeDecoration(
                shape: StadiumBorder(),
                gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xFFF58529), Color(0xFFDD2A7B), Color(0xFF8134AF)]),
              ),
              child: Pill('إنستغرام', height: 44, bg: Colors.transparent, icon: Lu.instagram, onTap: () => openUrl(app.instagramUrl)),
            ),
          ),
        ]),
      ]),
    );
  }
}

class AuthForm extends StatefulWidget {
  const AuthForm({super.key});
  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  String mode = 'login'; // login | setup | reset
  final phone = TextEditingController();
  final user = TextEditingController();
  final orderId = TextEditingController();
  String err = '';
  bool busy = false;

  String _clean(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _login() async {
    final app = AppScope.read(context);
    final ph = phone.text.trim();
    final u = _clean(user.text);
    if (ph.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => err = 'أدخل رقم الهاتف بشكل صحيح');
      return;
    }
    if (u.characters.length < 2) {
      setState(() => err = 'اكتب اسمك');
      return;
    }
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final cur = app.customer;
      final r = await app.customerRpc('customer_login', {'p_phone': ph, 'p_username': u, 'p_token': cur?.token});
      if (r is! Map || r['ok'] != true) {
        setState(() {
          err = r is Map ? strOf(r['error'], 'تعذّر تسجيل الدخول') : 'تعذّر تسجيل الدخول';
          busy = false;
        });
        return;
      }
      final c = Customer.fromJson({'token': strOf(r['token'], cur?.token ?? ''), 'name': strOf(r['name']), 'phone': strOf(r['phone'], ph)});
      if (c != null) app.setCustomer(c);
      showToast('أهلاً فيك 👋');
    } catch (_) {
      setState(() => err = 'تعذّر الاتصال، حاول مجدداً');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _setup() async {
    final app = AppScope.read(context);
    final ph = phone.text.trim();
    final u = _clean(user.text);
    final oid = orderId.text.trim();
    if (ph.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => err = 'أدخل رقم الهاتف بشكل صحيح');
      return;
    }
    if (mode == 'reset' && oid.isEmpty) {
      setState(() => err = 'اكتب رقم أحد طلباتك');
      return;
    }
    if (u.characters.length < 2) {
      setState(() => err = 'اكتب اسمك');
      return;
    }
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final cur = app.customer;
      final r = await app.customerRpc('customer_account_setup', {'p_phone': ph, 'p_order_id': oid, 'p_username': u, 'p_token': cur?.token});
      if (r is! Map || r['ok'] != true) {
        setState(() {
          err = r is Map ? strOf(r['error'], 'تعذّر إنشاء الحساب') : 'تعذّر إنشاء الحساب';
          busy = false;
        });
        return;
      }
      final c = Customer.fromJson({'token': strOf(r['token'], cur?.token ?? ''), 'name': strOf(r['name']), 'phone': strOf(r['phone'], ph)});
      if (c == null) {
        setState(() {
          err = 'تعذّر إنشاء الحساب';
          busy = false;
        });
        return;
      }
      app.setCustomer(c);
      showToast(r['reset'] == true ? 'تم حفظ الاسم ✅' : 'تم إنشاء حسابك ✅');
    } catch (_) {
      setState(() => err = 'تعذّر الاتصال، حاول مجدداً');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final login = mode == 'login';
    final reset = mode == 'reset';
    return Card2(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (login) ...[
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(18)),
              child: const Center(child: LIcon(Lu.userRound, size: 28, color: DripColors.brand)),
            ),
          ),
          const SizedBox(height: 12),
          Text('سجّل دخولك', textAlign: TextAlign.center, style: ts(16, w9)),
          const SizedBox(height: 4),
          Text('باسمك ورقم هاتفك، وطلباتك بتنحفظ بحسابك وبتشوفها من أي جهاز.', textAlign: TextAlign.center, style: ts(12, w7, DripColors.stone500, 1.6)),
        ] else ...[
          Text(reset ? 'غيّر الاسم المسجّل' : 'اعمل حسابك', style: ts(16, w9)),
          const SizedBox(height: 4),
          Text(reset ? 'اكتب رقم الهاتف ورقم أحد طلباتك (موجود برسالة التأكيد أو بالفاتورة)، والاسم اللي بدك تدخل فيه.' : 'اسمك ورقم هاتفك بس. أي طلب بتعمله وإنت داخل بينحفظ بحسابك.',
              style: ts(12, w7, DripColors.stone500, 1.6)),
        ],
        const SizedBox(height: 14),
        TextField(controller: phone, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: ts(14, w7), decoration: fieldDeco('رقم الهاتف')),
        if (reset) ...[
          const SizedBox(height: 10),
          TextField(controller: orderId, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: ts(14, w7), decoration: fieldDeco('رقم الطلب مثل DRP-12345678')),
        ],
        const SizedBox(height: 10),
        TextField(controller: user, maxLength: 60, style: ts(14, w8), onSubmitted: (_) => login ? _login() : _setup(), decoration: fieldDeco('اسمك').copyWith(counterText: '')),
        if (!login) Text('بتدخل بعدين بنفس الاسم ونفس الرقم.', style: ts(11, w7, DripColors.stone400)),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: ts(12, w8, DripColors.red600, 1.5))),
        const SizedBox(height: 12),
        Pill(login ? 'دخول' : (reset ? 'حفظ' : 'إنشاء الحساب'), loading: busy, onTap: login ? _login : _setup),
        const SizedBox(height: 8),
        if (login)
          Row(children: [
            TextButton(onPressed: () => setState(() {
                  mode = 'setup';
                  err = '';
                }), child: Text('أول مرة؟ اعمل حساب', style: ts(12, w8, DripColors.brand))),
            const Spacer(),
            TextButton(onPressed: () => setState(() {
                  mode = 'reset';
                  err = '';
                }), child: Text('ما عم يقبل اسمي؟', style: ts(12, w8, DripColors.stone500))),
          ])
        else
          TextButton(onPressed: () => setState(() {
                mode = 'login';
                err = '';
              }), child: Text('عندي حساب — تسجيل الدخول', style: ts(12, w8, DripColors.stone500))),
      ]),
    );
  }
}

class AccountBanner extends StatefulWidget {
  final Customer customer;
  final bool change;
  final Future<void> Function() onDone;
  const AccountBanner({super.key, required this.customer, this.change = false, required this.onDone});
  @override
  State<AccountBanner> createState() => _AccountBannerState();
}

class _AccountBannerState extends State<AccountBanner> {
  late final phone = TextEditingController(text: widget.customer.phone);
  late final user = TextEditingController(text: widget.change ? '' : widget.customer.name);
  String err = '';
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return CustomPaint(
      painter: _DashBorder(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: DripColors.brandSoft, borderRadius: BorderRadius.circular(14)),
              child: const Center(child: LIcon(Lu.shieldCheck, size: 20, color: DripColors.brand)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.change ? 'غيّر اسم الدخول' : 'احفظ طلباتك بحساب', style: ts(14, w9)),
                Text(widget.change ? 'الاسم الجديد بيصير هو اللي بتدخل فيه.' : 'اكتب اسمك، وادخل على طلباتك من أي جهاز باسمك ورقمك.', style: ts(11, w7, DripColors.stone500, 1.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: ts(13, w7), decoration: fieldDeco('رقم الهاتف اللي طلبت فيه', dense: true)),
          const SizedBox(height: 8),
          TextField(controller: user, maxLength: 60, style: ts(13, w8), decoration: fieldDeco('اسمك', dense: true).copyWith(counterText: '')),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, style: ts(12, w8, DripColors.red600))),
          const SizedBox(height: 10),
          Pill(widget.change ? 'حفظ الاسم' : 'إنشاء الحساب', height: 42, fontSize: 12, loading: busy, onTap: () async {
            final ph = phone.text.trim();
            final u = user.text.trim().replaceAll(RegExp(r'\s+'), ' ');
            if (ph.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => err = 'أدخل رقم الهاتف بشكل صحيح');
      return;
    }
            if (u.characters.length < 2) {
      setState(() => err = 'اكتب اسمك');
      return;
    }
            setState(() {
              busy = true;
              err = '';
            });
            try {
              final r = await app.customerRpc('customer_account_setup', {'p_phone': ph, 'p_order_id': '', 'p_username': u, 'p_token': widget.customer.token});
              if (r is! Map || r['ok'] != true) {
                setState(() {
                  err = r is Map ? strOf(r['error'], 'تعذّر إنشاء الحساب') : 'تعذّر إنشاء الحساب';
                  busy = false;
                });
                return;
              }
              final c = Customer.fromJson({'token': strOf(r['token'], widget.customer.token), 'name': strOf(r['name']), 'phone': strOf(r['phone'], ph)});
              if (c != null) app.setCustomer(c);
              showToast(r['reset'] == true ? 'تم حفظ الاسم ✅' : 'تم إنشاء حسابك ✅');
              await widget.onDone();
            } catch (_) {
              setState(() => err = 'تعذّر الاتصال، حاول مجدداً');
            }
            if (mounted) setState(() => busy = false);
          }),
        ]),
      ),
    );
  }
}

class _DashBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24));
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    final p = Paint()
      ..color = const Color(0xFFE9C8B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
