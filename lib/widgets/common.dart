import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/format.dart';

/// شريط علوي موحّد: كحلي مع خط برتقالي سفلي (ألوان الأيقونة).
AppBar brandAppBar(String title, {Color? color, List<Widget>? actions, String? subtitle}) {
  return AppBar(
    title: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.orange, fontSize: 13, fontWeight: FontWeight.w600),
          ),
      ],
    ),
    centerTitle: true,
    toolbarHeight: subtitle == null ? 60 : 68,
    backgroundColor: color ?? AppColors.navy,
    foregroundColor: Colors.white,
    elevation: 0,
    scrolledUnderElevation: 0,
    actions: actions,
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(4),
      child: SizedBox(
        height: 4,
        width: double.infinity,
        child: ColoredBox(color: AppColors.orange),
      ),
    ),
  );
}

/// شكل موحّد لحقول الإدخال.
InputDecoration fieldDecoration({
  required String label,
  String? hint,
  IconData? icon,
  Color? color,
}) {
  final Color accent = color ?? AppColors.orange;
  OutlineInputBorder border(Color c, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: width),
    );
  }

  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, color: color ?? AppColors.navy),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: border(AppColors.line),
    enabledBorder: border(AppColors.line),
    focusedBorder: border(accent, 2.2),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 2),
    labelStyle: const TextStyle(fontSize: 15, color: AppColors.muted),
    floatingLabelStyle: const TextStyle(fontSize: 15, color: AppColors.navy, fontWeight: FontWeight.w700),
  );
}

/// أيقونة لا تنعكس مع اتجاه النص (لأسهم التنقل).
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

/// بطاقة بيضاء بحدود خفيفة.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x141B3556), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 5,
            height: 22,
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// رسالة عند عدم وجود بيانات.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 48, color: AppColors.muted.withAlpha(140)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// يعرض مجاميع كل عملة في سطر مستقل.
class MoneyLines extends StatelessWidget {
  const MoneyLines({
    super.key,
    required this.lines,
    required this.style,
    this.alignment = CrossAxisAlignment.start,
  });

  final List<String> lines;
  final TextStyle style;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final String line in lines) Text(line, style: style),
      ],
    );
  }
}

/// شريط اختيار الشهر (السابق / التالي) مع زر "كل الفترات".
class MonthBar extends StatelessWidget {
  const MonthBar({
    super.key,
    required this.month,
    required this.allMode,
    required this.onMonthChanged,
    required this.onAllModeChanged,
  });

  final DateTime month;
  final bool allMode;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<bool> onAllModeChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: 'الشهر السابق',
            onPressed: allMode ? null : () => onMonthChanged(DateTime(month.year, month.month - 1)),
            icon: const DirectionalIcon(Icons.chevron_right, color: AppColors.navy),
          ),
          Expanded(
            child: Text(
              allMode ? 'كل الفترات' : monthTitle(month),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.navy),
            ),
          ),
          IconButton(
            tooltip: 'الشهر التالي',
            onPressed: allMode ? null : () => onMonthChanged(DateTime(month.year, month.month + 1)),
            icon: const DirectionalIcon(Icons.chevron_left, color: AppColors.navy),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: FilterChip(
              label: const Text('الكل', style: TextStyle(fontWeight: FontWeight.w700)),
              selected: allMode,
              showCheckmark: false,
              selectedColor: AppColors.orange,
              backgroundColor: Colors.white,
              side: BorderSide(color: allMode ? AppColors.orange : AppColors.line),
              onSelected: onAllModeChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر "عنوان ..... قيمة" داخل بطاقات الملخص.
class StatLine extends StatelessWidget {
  const StatLine({
    super.key,
    required this.label,
    required this.lines,
    this.color = AppColors.text,
    this.labelColor = AppColors.muted,
    this.size = 16,
    this.bold = false,
  });

  final String label;
  final List<String> lines;
  final Color color;
  final Color labelColor;
  final double size;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: size - 1,
                color: labelColor,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          MoneyLines(
            lines: lines,
            alignment: CrossAxisAlignment.end,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}
