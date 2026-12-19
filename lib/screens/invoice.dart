import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/widgets.dart';

Future<void> openInvoice(BuildContext context, Map<String, dynamic> o) {
  return Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceScreen(order: o)));
}

/// فاتورة الطلب — نفس محتوى فاتورة الموقع
class InvoiceScreen extends StatelessWidget {
  final Map<String, dynamic> order;
  const InvoiceScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final o = order;
    final local = o['is_governorates'] == false;
    String m(dynamic v) {
      final n = numOf(v);
      final syp = app.fmtSYP(n);
      return local && syp.isNotEmpty ? syp : fmtUSDText(n);
    }

    final items = (o['items'] is List ? o['items'] as List : const []).whereType<Map>().toList();
    final status = {'new': 'قيد المراجعة', 'confirmed': 'تم التأكيد', 'shipped': 'تم الشحن', 'delivered': 'تم التسليم', 'rejected': 'ملغي'}[strOf(o['status'])] ?? strOf(o['status']);
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 96, child: Text(k, style: ts(12.5, FontWeight.w500, DripColors.stone500))),
            Expanded(child: Text(v, style: ts(12.5, w8))),
          ]),
        );
    Widget row(String k, String v, {bool bold = false, Color c = DripColors.stone700}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(k, style: ts(bold ? 15.0 : 13.0, bold ? w9 : FontWeight.w500, c))),
            Text(v, style: ts(bold ? 15.0 : 13.0, bold ? w9 : w7, c)),
          ]),
        );
    return Scaffold(
      backgroundColor: DripColors.stone100,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Text('فاتورة الطلب', style: ts(17, w9)),
        centerTitle: true,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/images/logo.webp', width: 52, height: 52)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Drip Coffee Tools', style: ts(16, w9)),
                  Text('dripsyr.com · ${app.phoneDisplay}', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: ts(11, w6, DripColors.stone500)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('فاتورة', style: ts(12, w7, DripColors.stone500)),
                Text(strOf(o['id']), textDirection: TextDirection.ltr, style: ts(14, w9, DripColors.brand)),
              ]),
            ]),
            const Divider(height: 28, color: DripColors.stone200),
            kv('التاريخ', strOf(o['order_date'])),
            kv('الاسم', strOf(o['customer_name'])),
            kv('الهاتف', strOf(o['phone'])),
            kv('المدينة', strOf(o['city'])),
            if (strOf(o['address']).isNotEmpty) kv('العنوان', strOf(o['address'])),
            kv('الدفع', o['payment_method'] == 'shamcash' ? 'شام كاش' : 'عند الاستلام'),
            if (strOf(o['shipping_label']).isNotEmpty) kv('الشحن', strOf(o['shipping_label'])),
            kv('الحالة', status),
            const Divider(height: 28, color: DripColors.stone200),
            for (final it in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(strOf(it['name']), style: ts(13, w7)),
                      if (strOf(it['weight_label']).isNotEmpty || strOf(it['color']).isNotEmpty)
                        Text([strOf(it['weight_label']), strOf(it['color'])].where((e) => e.isNotEmpty).join(' · '), style: ts(11, w6, DripColors.stone400)),
                    ]),
                  ),
                  Text('×${intOf(it['qty'], 1)}', style: ts(12, w7, DripColors.stone500)),
                  const SizedBox(width: 14),
                  SizedBox(width: 90, child: Text(m(numOf(it['price']) * intOf(it['qty'], 1)), textAlign: TextAlign.left, style: ts(13, w8))),
                ]),
              ),
            const Divider(height: 24, color: DripColors.stone200),
            if (numOf(o['subtotal']) > 0) row('المجموع الفرعي', m(o['subtotal'])),
            if (numOf(o['discount']) > 0) row('الخصم', '-${m(o['discount'])}', c: DripColors.emerald700),
            if (numOf(o['shipping']) > 0) row('التوصيل', m(o['shipping'])),
            if (numOf(o['cod_fee']) > 0) row('رسوم الدفع عند الاستلام', fmtUSDText(numOf(o['cod_fee']))),
            row('الإجمالي', m(o['total']), bold: true, c: DripColors.brand),
            const SizedBox(height: 18),
            Text('شكراً لتسوّقك من Drip ☕', textAlign: TextAlign.center, style: ts(13, w8, DripColors.stone500)),
          ]),
        ),
        const SizedBox(height: 12),
        Text('صوّر الشاشة لتحفظ الفاتورة، أو افتحها من «طلباتي» بأي وقت.', textAlign: TextAlign.center, style: ts(11.5, w7, DripColors.stone500)),
      ]),
    );
  }
}
