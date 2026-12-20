import 'package:flutter/material.dart';

import '../models/block.dart';
import '../models/sale.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/sales_summary.dart';

/// بطاقة بيعة واحدة: القبض والربح كلٌّ لحاله.
class SaleTile extends StatelessWidget {
  const SaleTile({
    super.key,
    required this.sale,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    required this.onShare,
  });

  final Sale sale;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final BlockProduct p = BlockProduct.byKey(sale.product);
    final bool loss = sale.profit < 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: const Color(0x331B3556),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        p.title,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sale.customer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'خيارات',
                      icon: const Icon(Icons.more_vert, color: AppColors.navy),
                      onSelected: (String v) {
                        if (v == 'pdf') onShare();
                        if (v == 'edit') onEdit();
                        if (v == 'delete') onDelete();
                      },
                      itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'pdf',
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.picture_as_pdf_outlined, color: AppColors.navy),
                              SizedBox(width: 10),
                              Text('طباعة / مشاركة'),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.edit_outlined, color: AppColors.navy),
                              SizedBox(width: 10),
                              Text('تعديل'),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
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
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 2),
                  child: Text(
                    '${formatPieces(sale.pieces)} × ${formatMoney(sale.unitPrice, sale.currency)}'
                    '${sale.transportTotal > 0 ? '  •  نقل ${sale.trips} نقلة' : ''}',
                    style: const TextStyle(fontSize: 14, color: AppColors.text),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _Box(
                          label: 'القبض',
                          value: formatMoney(sale.collected, sale.currency),
                          bg: AppColors.navy,
                          fg: AppColors.orange,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Box(
                          label: loss ? 'خسارة' : 'الربح',
                          value: formatMoney(sale.profit, sale.currency),
                          bg: loss ? const Color(0xFFFDECEA) : const Color(0xFFE3F7EF),
                          fg: loss ? AppColors.danger : const Color(0xFF0E8A63),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Icon(Icons.access_time, size: 14, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text(formatDateTime(sale.soldAt), style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.value, required this.bg, required this.fg});

  final String label;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 12, color: bg == AppColors.navy ? Colors.white70 : fg),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg)),
          ),
        ],
      ),
    );
  }
}
