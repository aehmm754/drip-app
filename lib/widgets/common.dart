import 'package:flutter/material.dart';

import '../theme.dart';

/// شريط علوي موحّد.
AppBar brandAppBar(String title, {Color? color, List<Widget>? actions}) {
  return AppBar(
    title: Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 19,
      ),
    ),
    centerTitle: true,
    backgroundColor: color ?? AppColors.navy,
    foregroundColor: Colors.white,
    elevation: 0,
    scrolledUnderElevation: 0,
    actions: actions,
  );
}

/// شكل موحّد لحقول الإدخال.
InputDecoration fieldDecoration({
  required String label,
  String? hint,
  IconData? icon,
  Color? color,
}) {
  final Color accent = color ?? AppColors.navy;
  OutlineInputBorder border(Color c, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: width),
    );
  }

  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, color: accent),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: border(AppColors.line),
    enabledBorder: border(AppColors.line),
    focusedBorder: border(accent, 2),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 2),
    labelStyle: const TextStyle(fontSize: 15),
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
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
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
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
