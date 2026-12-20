import 'package:flutter/material.dart';

/// أقسام الدفعات الأربعة.
class PaymentCategory {
  const PaymentCategory({
    required this.key,
    required this.title,
    required this.shortTitle,
    required this.icon,
    required this.color,
    required this.detailsHint,
    required this.dateLabel,
  });

  final String key;
  final String title;
  final String shortTitle;
  final IconData icon;
  final Color color;
  final String detailsHint;
  final String dateLabel;

  static const PaymentCategory labor = PaymentCategory(
    key: 'labor',
    title: 'يومية / أجر العمال',
    shortTitle: 'يومية',
    icon: Icons.engineering,
    color: Color(0xFF13A386),
    detailsHint: 'مثال: 5 أيام، أو ملاحظة للعمال',
    dateLabel: 'تاريخ الدفع',
  );

  static const PaymentCategory cement = PaymentCategory(
    key: 'cement',
    title: 'شمينتو',
    shortTitle: 'شمينتو',
    icon: Icons.inventory_2,
    color: Color(0xFF3F7BD8),
    detailsHint: 'مثال: 100 كيس',
    dateLabel: 'تاريخ التسليم',
  );

  static const PaymentCategory gravel = PaymentCategory(
    key: 'gravel',
    title: 'بحص',
    shortTitle: 'بحص',
    icon: Icons.terrain,
    color: Color(0xFFA46A34),
    detailsHint: 'مثال: نقلة، أو 3 أمتار',
    dateLabel: 'تاريخ التسليم',
  );

  static const PaymentCategory diesel = PaymentCategory(
    key: 'diesel',
    title: 'مازوت',
    shortTitle: 'مازوت',
    icon: Icons.local_gas_station,
    color: Color(0xFFE04A3A),
    detailsHint: 'مثال: 200 ليتر',
    dateLabel: 'تاريخ التسليم',
  );

  static const List<PaymentCategory> all = <PaymentCategory>[
    labor,
    cement,
    gravel,
    diesel,
  ];

  static PaymentCategory byKey(String key) {
    for (final PaymentCategory c in all) {
      if (c.key == key) return c;
    }
    return labor;
  }
}
