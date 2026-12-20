import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/block.dart';
import '../models/production.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/number_input_formatter.dart';
import 'common.dart';
import 'date_time_picker.dart';

/// نافذة سفلية لتسجيل كمية إنتاج (ليوم أو لأي فترة).
class ProductionSheet extends StatefulWidget {
  const ProductionSheet({super.key, this.editing, this.initialProduct});

  final ProductionEntry? editing;
  final BlockProduct? initialProduct;

  @override
  State<ProductionSheet> createState() => _ProductionSheetState();
}

class _ProductionSheetState extends State<ProductionSheet> {
  final TextEditingController _qtyCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  late BlockProduct _product;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ProductionEntry? e = widget.editing;
    _product = widget.initialProduct ?? BlockProduct.b12;
    _date = DateTime.now();
    if (e != null) {
      _product = BlockProduct.byKey(e.product);
      _qtyCtrl.text = formatNumber(e.quantity.toDouble());
      _notesCtrl.text = e.notes ?? '';
      _date = e.producedAt;
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? d = await showAppDateTimePicker(
      context,
      initial: _date,
      withTime: false,
      title: 'تاريخ الإنتاج',
    );
    if (d != null && mounted) {
      setState(() => _date = DateTime(d.year, d.month, d.day, 12));
    }
  }

  void _save() {
    final int qty = (parseAmount(_qtyCtrl.text) ?? 0).round();
    if (qty <= 0) {
      setState(() => _error = 'أدخل الكمية المنتجة');
      return;
    }
    Navigator.of(context).pop(
      ProductionEntry(
        id: widget.editing?.id,
        product: _product.key,
        quantity: qty,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        producedAt: _date,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + keyboard),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.editing == null ? 'تسجيل إنتاج' : 'تعديل الإنتاج',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                for (final BlockProduct p in BlockProduct.all) ...<Widget>[
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          p.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.key == _product.key ? Colors.white : AppColors.navy,
                          ),
                        ),
                      ),
                      selected: p.key == _product.key,
                      showCheckmark: false,
                      selectedColor: AppColors.navy,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: p.key == _product.key ? AppColors.orange : AppColors.line, width: 1.6),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onSelected: (bool _) => setState(() => _product = p),
                    ),
                  ),
                  if (p != BlockProduct.all.last) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _qtyCtrl,
              autofocus: widget.editing == null,
              keyboardType: TextInputType.number,
              inputFormatters: const <TextInputFormatter>[ThousandsInputFormatter()],
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              decoration: fieldDecoration(label: 'الكمية المنتجة (قطعة) *', icon: Icons.grid_view_rounded)
                  .copyWith(errorText: _error),
              onChanged: (String _) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            Material(
              color: AppColors.orangeSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: AppColors.orange.withAlpha(150)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickDate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.calendar_month, color: AppColors.orangeDark, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text('تاريخ الإنتاج', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                            Text(
                              '${kWeekdayName(_date)}  ${formatDate(_date)}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit_calendar_outlined, color: AppColors.navy),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              style: const TextStyle(fontSize: 16),
              decoration: fieldDecoration(
                label: 'ملاحظات (اختياري)',
                hint: 'مثال: إنتاج أسبوع كامل',
                icon: Icons.notes,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.navyDark,
                minimumSize: const Size.fromHeight(58),
                textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 19, fontWeight: FontWeight.w700),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('حفظ الإنتاج'),
            ),
          ],
        ),
      ),
    );
  }
}
