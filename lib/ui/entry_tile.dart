import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../theme.dart';
import 'common.dart';

/// سطر عملية في القوائم. الضغط يفتح التعديل.
class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry, required this.onTap, this.showDate = false, this.trailingNote});

  final Entry entry;
  final VoidCallback onTap;
  final bool showDate;

  /// نص صغير تحت المبلغ (مثل الرصيد الجاري في كشف الحساب).
  final String? trailingNote;

  @override
  Widget build(BuildContext context) {
    final Entry e = entry;
    final ExpenseCategory? cat =
        (e.type == EntryType.pay || e.type == EntryType.goods) && e.category != null ? ExpenseCategory.byKey(e.category) : null;
    final BlockProduct? product =
        (e.type == EntryType.sale || e.type == EntryType.production) ? BlockProduct.byKey(e.product) : null;

    final List<String> meta = <String>[e.type.title];
    if (cat != null) meta.add(cat.title);
    if (product != null && e.type == EntryType.sale) {
      meta.add('${formatQty(e.pieces)} ${product.title}');
    }
    if (e.type == EntryType.pay && e.settles) meta.add('من الحساب');
    meta.add(showDate ? formatDateTime(e.at) : formatTime(e.at));

    final String details = (e.details ?? '').trim();
    final double remaining = e.remaining;

    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: <Widget>[
              TypeAvatar(color: e.type.color, icon: cat?.icon ?? e.type.icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                    ),
                    Text(
                      meta.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.text, height: 1.35),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  EntryAmountText(e),
                  if (e.type == EntryType.sale && e.profit != 0)
                    Text(
                      'ربح ${formatMoney(e.profit, e.currency)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: e.profit < 0 ? AppColors.danger : AppColors.inn,
                      ),
                    ),
                  if (remaining > 0.005)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Pill(
                        e.type == EntryType.sale ? 'دين ${formatNumber(remaining)}' : 'باقي ${formatNumber(remaining)}',
                        color: e.type == EntryType.sale ? AppColors.inn : AppColors.out,
                      ),
                    ),
                  if (trailingNote != null)
                    Text(trailingNote!, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// عنوان يوم في السجل مع صافي اليوم.
class DayHeader extends StatelessWidget {
  const DayHeader({super.key, required this.day, this.trailing});

  final DateTime day;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bg,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              dayTitle(day),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.muted),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}
