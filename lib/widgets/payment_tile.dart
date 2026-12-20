import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../theme.dart';
import '../utils/format.dart';

/// بطاقة دفعة واحدة في القوائم.
class PaymentTile extends StatelessWidget {
  const PaymentTile({
    super.key,
    required this.payment,
    this.onEdit,
    this.onDelete,
  });

  final Payment payment;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final PaymentCategory cat = PaymentCategory.byKey(payment.category);
    final String detailsText = (payment.details ?? '').trim();
    final bool hasDetails = detailsText.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        elevation: 1.5,
        shadowColor: const Color(0x331B3556),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              width: 52,
              color: cat.color.withAlpha(24),
              alignment: Alignment.center,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cat.color, borderRadius: BorderRadius.circular(12)),
                child: Icon(cat.icon, color: Colors.white, size: 21),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: cat.color.withAlpha(30),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              cat.shortTitle,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: cat.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              payment.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatMoney(payment.amount, payment.currency),
                            style: const TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      if (hasDetails)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            detailsText,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.text,
                              height: 1.4,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.access_time, size: 14, color: AppColors.muted),
                            const SizedBox(width: 4),
                            Text(
                              formatDateTime(payment.paidAt),
                              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (onEdit != null || onDelete != null)
              PopupMenuButton<String>(
                tooltip: 'خيارات',
                icon: const Icon(Icons.more_vert, color: AppColors.navy),
                onSelected: (String v) {
                  if (v == 'edit') {
                    onEdit?.call();
                  } else if (v == 'delete') {
                    onDelete?.call();
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.edit_outlined, color: AppColors.navy),
                        SizedBox(width: 10),
                        Text('تعديل'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.delete_outline, color: AppColors.danger),
                        SizedBox(width: 10),
                        Text('حذف', style: TextStyle(color: AppColors.danger)),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        ),
      ),
    );
  }
}
