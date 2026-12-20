import 'package:flutter/material.dart';

import '../models/block.dart';
import '../models/production.dart';
import '../models/sale.dart';
import '../screens/sale_form_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/production_sheet.dart';
import 'format.dart';
import 'report_pdf.dart';
import 'sales_summary.dart';
import 'share_helpers.dart';

/// فتح شاشة بيعة جديدة (وبعد "حفظ وطباعة" تظهر خيارات PDF).
Future<void> openNewSale(BuildContext context, {BlockProduct? product}) async {
  final Sale? saved = await Navigator.of(context).push<Sale>(
    MaterialPageRoute<Sale>(builder: (BuildContext _) => SaleFormScreen(initialProduct: product)),
  );
  if (saved != null && context.mounted) {
    await showSaleShareSheet(context, saved);
  }
}

Future<void> openEditSale(BuildContext context, Sale sale) async {
  final Sale? saved = await Navigator.of(context).push<Sale>(
    MaterialPageRoute<Sale>(builder: (BuildContext _) => SaleFormScreen(editing: sale)),
  );
  if (saved != null && context.mounted) {
    await showSaleShareSheet(context, saved);
  }
}

Future<void> deleteSaleFlow(BuildContext context, Sale sale) async {
  final AppController controller = AppScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final bool ok = await showConfirmDialog(
    context,
    title: 'حذف البيعة',
    message:
        'هل تريد حذف بيعة "${sale.customer}" (${BlockProduct.byKey(sale.product).title} - ${formatPieces(sale.pieces)})؟\nلا يمكن التراجع عن الحذف.',
    confirmText: 'حذف',
    destructive: true,
  );
  final int? id = sale.id;
  if (!ok || id == null) return;
  await controller.database.deleteSale(id);
  controller.dataChanged();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('تم حذف البيعة')));
}

/// خيارات مشاركة / طباعة بيعة واحدة.
Future<void> showSaleShareSheet(BuildContext context, Sale sale) async {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final String? choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (BuildContext ctx) {
      Widget item(String value, IconData icon, String title, String sub) {
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.navy,
            child: Icon(icon, color: AppColors.orange),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
          subtitle: Text(sub),
          onTap: () => Navigator.of(ctx).pop(value),
        );
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'بيعة ${sale.customer}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy),
            ),
            const SizedBox(height: 6),
            item('invoice', Icons.receipt_long, 'فاتورة PDF للزبون', 'بدون التكلفة والربح'),
            item('internal', Icons.picture_as_pdf, 'كشف PDF داخلي', 'مع التكلفة وصافي الربح'),
            item('text', Icons.chat_outlined, 'نص واتساب', 'فاتورة مختصرة كنص'),
            const SizedBox(height: 10),
          ],
        ),
      );
    },
  );
  if (choice == null) return;
  try {
    if (choice == 'text') {
      await shareText(buildSaleText(sale, internal: false), subject: 'فاتورة بيع - مكبس الصحن');
      return;
    }
    final bool internal = choice == 'internal';
    messenger.showSnackBar(const SnackBar(content: Text('جارِ تجهيز ملف PDF...'), duration: Duration(seconds: 2)));
    final bytes = await buildSalePdf(sale, internal: internal);
    final String name = cleanName(sale.customer).replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_');
    await shareBytesAsFile(
      bytes,
      '${internal ? 'sale' : 'invoice'}_${sale.id ?? ''}_$name.pdf',
      'application/pdf',
      subject: internal ? 'كشف بيعة - مكبس الصحن' : 'فاتورة بيع - مكبس الصحن',
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('تعذرت المشاركة: $e')));
  }
}

/// إضافة / تعديل تسجيل إنتاج.
Future<void> openProductionSheet(BuildContext context, {ProductionEntry? editing, BlockProduct? product}) async {
  final AppController controller = AppScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final ProductionEntry? result = await showModalBottomSheet<ProductionEntry>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.bg,
    builder: (BuildContext ctx) => ProductionSheet(editing: editing, initialProduct: product),
  );
  if (result == null) return;
  if (result.id == null) {
    await controller.database.insertProduction(result);
  } else {
    await controller.database.updateProduction(result);
  }
  controller.dataChanged();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(editing == null ? 'تم تسجيل الإنتاج' : 'تم تعديل الإنتاج')));
}

Future<void> deleteProductionFlow(BuildContext context, ProductionEntry e) async {
  final AppController controller = AppScope.of(context);
  final bool ok = await showConfirmDialog(
    context,
    title: 'حذف تسجيل الإنتاج',
    message: 'حذف ${formatPieces(e.quantity)} ${BlockProduct.byKey(e.product).title} بتاريخ ${formatDate(e.producedAt)}؟',
    confirmText: 'حذف',
    destructive: true,
  );
  final int? id = e.id;
  if (!ok || id == null) return;
  await controller.database.deleteProduction(id);
  controller.dataChanged();
}
