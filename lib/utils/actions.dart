import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../screens/add_payment_screen.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import 'format.dart';

/// فتح شاشة إضافة دفعة جديدة لقسم معيّن.
Future<void> openAddPayment(BuildContext context, PaymentCategory category) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => AddPaymentScreen(category: category),
    ),
  );
}

/// فتح شاشة تعديل دفعة.
Future<void> openEditPayment(BuildContext context, Payment payment) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => AddPaymentScreen(
        category: PaymentCategory.byKey(payment.category),
        editing: payment,
      ),
    ),
  );
}

/// حذف دفعة بعد رسالة تأكيد.
Future<void> deletePaymentFlow(BuildContext context, Payment payment) async {
  final AppController controller = AppScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final bool ok = await showConfirmDialog(
    context,
    title: 'حذف الدفعة',
    message:
        'هل تريد حذف دفعة "${payment.name}" بمبلغ ${formatMoney(payment.amount, payment.currency)}؟\nلا يمكن التراجع عن الحذف.',
    confirmText: 'حذف',
    destructive: true,
  );
  if (!ok) return;
  final int? id = payment.id;
  if (id == null) return;
  await controller.database.deletePayment(id);
  controller.dataChanged();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('تم حذف الدفعة')));
}
