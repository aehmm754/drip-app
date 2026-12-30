import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../theme.dart';

/// شريط علوي أبيض بسيط.
AppBar plainAppBar(
  String title, {
  List<Widget>? actions,
  Widget? leading,
  PreferredSizeWidget? bottom,
  String? subtitle,
}) {
  return AppBar(
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    foregroundColor: AppColors.navy,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    titleSpacing: 16,
    leading: leading,
    actions: actions,
    bottom: bottom,
    shape: const Border(bottom: BorderSide(color: AppColors.line)),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy),
        ),
        if (subtitle != null)
          Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.1)),
      ],
    ),
  );
}

/// شكل موحّد لحقول الإدخال.
InputDecoration fieldDecoration({
  required String label,
  String? hint,
  IconData? icon,
  Color? color,
  Widget? suffix,
  String? helper,
}) {
  final Color accent = color ?? AppColors.orange;
  OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    helperStyle: const TextStyle(fontSize: 12, color: AppColors.muted),
    prefixIcon: icon == null ? null : Icon(icon, color: AppColors.muted),
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    labelStyle: const TextStyle(fontSize: 15, color: AppColors.muted),
    floatingLabelStyle: const TextStyle(fontSize: 15, color: AppColors.navy, fontWeight: FontWeight.w700),
    hintStyle: const TextStyle(color: Color(0xFFA3ADBD)),
    border: border(AppColors.line),
    enabledBorder: border(AppColors.line),
    focusedBorder: border(accent, 2),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 2),
  );
}

/// أيقونة اتجاهية تنقلب مع اتجاه الكتابة.
class DirectionalIcon extends StatelessWidget {
  const DirectionalIcon(this.icon, {super.key, this.color, this.size});

  final IconData icon;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Icon(icon, color: color, size: size),
    );
  }
}

/// بطاقة بيضاء بحواف ناعمة.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding, this.onTap, this.color, this.margin});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
            ),
            padding: padding ?? const EdgeInsets.all(14),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// عنوان قسم مع زر اختياري.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 46, color: const Color(0xFFB5BFCD)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.muted, height: 1.6),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

/// أسطر مبالغ (سطر لكل عملة).
class MoneyLines extends StatelessWidget {
  const MoneyLines({super.key, required this.lines, required this.style, this.alignment = CrossAxisAlignment.start});

  final List<String> lines;
  final TextStyle style;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: <Widget>[for (final String l in lines) Text(l, style: style)],
    );
  }
}

/// دائرة ملونة فيها أيقونة نوع العملية.
class TypeAvatar extends StatelessWidget {
  const TypeAvatar({super.key, required this.color, required this.icon, this.size = 42});

  final Color color;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}

/// شارة صغيرة ملونة.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.filled = false, this.icon});

  final String text;
  final Color color;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? color : color.withAlpha(26),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: filled ? Colors.white : color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: filled ? Colors.white : color,
            ),
          ),
        ],
      ),
    );
  }
}

/// زر اختيار (حبة) لصف الخيارات.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = AppColors.navy,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: selected ? color : AppColors.line, width: 1.3),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 18, color: selected ? Colors.white : color),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// اختيار الفترة: شهر (السابق/التالي) أو كل الوقت.
class PeriodBar extends StatelessWidget {
  const PeriodBar({
    super.key,
    required this.month,
    required this.allTime,
    required this.onMonth,
    required this.onAllTime,
  });

  final DateTime month;
  final bool allTime;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<bool> onAllTime;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: <Widget>[
                IconButton(
                  tooltip: 'الشهر السابق',
                  visualDensity: VisualDensity.compact,
                  onPressed: allTime ? null : () => onMonth(DateTime(month.year, month.month - 1)),
                  icon: const DirectionalIcon(Icons.chevron_right_rounded),
                ),
                Expanded(
                  child: Text(
                    allTime ? 'كل الوقت' : monthTitle(month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.navy),
                  ),
                ),
                IconButton(
                  tooltip: 'الشهر التالي',
                  visualDensity: VisualDensity.compact,
                  onPressed: allTime ? null : () => onMonth(DateTime(month.year, month.month + 1)),
                  icon: const DirectionalIcon(Icons.chevron_left_rounded),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        ChoicePill(
          label: 'الكل',
          selected: allTime,
          color: AppColors.orangeDark,
          onTap: () => onAllTime(!allTime),
        ),
      ],
    );
  }
}

/// نص المبلغ الملوّن حسب نوع العملية.
class EntryAmountText extends StatelessWidget {
  const EntryAmountText(this.entry, {super.key, this.size = 16.5});

  final Entry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Entry e = entry;
    String text;
    Color color;
    switch (e.type) {
      case EntryType.pay:
        text = formatMoney(e.amount, e.currency);
        color = AppColors.out;
        break;
      case EntryType.collect:
        text = formatMoney(e.amount, e.currency);
        color = AppColors.inn;
        break;
      case EntryType.goods:
        text = formatMoney(e.amount, e.currency);
        color = AppColors.goods;
        break;
      case EntryType.sale:
        text = formatMoney(e.saleTotal, e.currency);
        color = AppColors.sale;
        break;
      case EntryType.production:
        text = '${formatQty(e.pieces)} قطعة';
        color = AppColors.production;
        break;
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
